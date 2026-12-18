#' Count patients or records by area from postcodes
#'
#' Matches postcodes to LSOAs or MSOAs **on your computer**, using the ONS
#' postcode lookup, and counts them by area. Postcodes are never sent to a
#' website or web service.
#'
#' @param data A data frame with one row per record, such as one row per
#'   patient or per appointment, and a column of postcodes. See "What your
#'   data should look like" below, and [example_appointments] for a made-up
#'   example.
#' @param postcode The column holding postcodes, such as `postcode` or
#'   `"postcode"`. Case and spacing do not matter. Terminated postcodes are
#'   matched as well as live ones.
#' @param level `"msoa"` (the default) or `"lsoa"`. MSOAs are bigger (about
#'   8,000 people each) and LSOAs smaller (about 1,600 people each). Smaller
#'   areas mean more small numbers, so more suppression.
#' @param id Optional column holding a patient identifier, such as an NHS
#'   number or a pseudonymised id. If given, each patient is counted once per
#'   area, and the counts are labelled "patients". If not, every row counts
#'   once, so a postcode appearing on three rows counts three times, and the
#'   counts are labelled "records". If the same patient appears with
#'   postcodes in two different areas, they are counted once in each area,
#'   and a message says how many patients this affected.
#' @param flag Optional column of `TRUE`/`FALSE` values, such as whether an
#'   appointment was missed. If given, the result has a numerator (rows or
#'   patients flagged `TRUE`), a denominator (all rows or patients) and the
#'   proportion. With `id`, a patient counts in the numerator if *any* of
#'   their rows is `TRUE` ("patients with at least one missed appointment").
#'   Without `id`, each row counts ("missed appointments out of all
#'   appointments"). Rows where `flag` is missing are left out and reported.
#' @param suppress_below Counts below this number are hidden. The default is
#'   set by [mmm_default_suppress_below()]. Use `NULL` to turn suppression off.
#' @param suppress_zeros Hide zeros too? The default is set by
#'   [mmm_default_suppress_zeros()].
#' @param lookup Where to find the postcode lookup. Leave as `NULL` to use
#'   the copy saved by [mmm_download_postcode_lookup()], or give the path to an
#'   NSPL zip or CSV file. The examples use the small [example_lookup].
#' @param quiet If `TRUE`, the summary of how many postcodes matched is not
#'   printed.
#'
#' @return A table with one row per area, with columns:
#'   * `area_code`, `area_name`: the area's ONS code and friendly name.
#'   * `n`: the count, or, if `flag` is given, `numerator`, `denominator`
#'     and `proportion`.
#'   * `suppressed`: `TRUE` where the counts are hidden because they are
#'     small. Hidden counts are `NA`.
#'
#'   Counts are **not rounded** here, so that proportions are worked out from
#'   exact numbers. [mmm_icb_map()] and [mmm_icb_plot()] round counts before drawing.
#'   If you share this table directly, round it first with your own rules.
#'
#' @section What your data should look like:
#' One row per record, with the postcode in its own column. Other columns
#' are ignored unless you name them in `id` or `flag`. Column names can be
#' anything. For example:
#'
#' ```
#'   patient_id postcode  dna
#'   P939316    NG7 3LJ   FALSE
#'   P626519    ng24 9hw  TRUE
#'   P626519    NG249HW   FALSE
#' ```
#'
#' Here the counts would be:
#' * `mmm_count_postcodes(data, postcode)`: 3 records (appointments).
#' * `mmm_count_postcodes(data, postcode, id = patient_id)`: 2 patients.
#' * `mmm_count_postcodes(data, postcode, flag = dna)`: 1 DNA out of 3 booked
#'   appointments.
#'
#' If your data is already counted by area, skip this function and pass
#' your table straight to [mmm_icb_map()] or [mmm_icb_plot()].
#'
#' @section Suppression with `flag`:
#' An area's row is hidden if the numerator, the denominator, or the
#' difference between them is below `suppress_below`. Otherwise someone
#' could work out a small number from the other two.
#'
#' @section Postcodes not counted:
#' A summary is printed of rows that were not counted, and why: missing
#' postcode, not a valid postcode, not found in the lookup, no fixed abode
#' (`ZZ99` codes), or outside England. The summary only ever shows numbers
#' of rows, never postcodes or ids.
#'
#' @export
#' @examples
#' # Made-up appointments, and a small lookup that covers their postcodes.
#' # With real data, run mmm_download_postcode_lookup() once and leave out
#' # `lookup`.
#' head(example_appointments)
#'
#' # Patients per MSOA
#' mmm_count_postcodes(example_appointments, postcode, id = patient_id,
#'                 lookup = example_lookup)
#'
#' # DNA rate per booked appointment
#' mmm_count_postcodes(example_appointments, postcode, flag = dna,
#'                 lookup = example_lookup)
mmm_count_postcodes <- function(data,
                            postcode,
                            level = c("msoa", "lsoa"),
                            id = NULL,
                            flag = NULL,
                            suppress_below = mmm_default_suppress_below(),
                            suppress_zeros = mmm_default_suppress_zeros(),
                            lookup = NULL,
                            quiet = FALSE) {
  data <- check_data_frame(data)
  level <- rlang::arg_match(level)
  check_threshold(suppress_below, "suppress_below")
  pc_col <- column_name(rlang::enquo(postcode), data, "postcode")
  if (is.null(pc_col)) {
    cli::cli_abort(c(
      "You need to say which column holds the postcodes.",
      "i" = "For example: {.code mmm_count_postcodes(my_data, postcode = postcode)}"
    ))
  }
  id_col <- column_name(rlang::enquo(id), data, "id")
  flag_col <- column_name(rlang::enquo(flag), data, "flag")
  if (!is.null(flag_col) && !is.logical(data[[flag_col]])) {
    cli::cli_abort(c(
      "The {.arg flag} column must hold {.code TRUE} or {.code FALSE} values.",
      "i" = "Column {.val {flag_col}} holds {.cls {class(data[[flag_col]])}} values.",
      "i" = "For example, make one with {.code my_data$missed <- my_data$status == \"DNA\"}."
    ))
  }

  lk <- get_lookup(lookup)
  pc <- mmm_normalise_postcode(data[[pc_col]])

  # Classify every row. Order matters: the first matching reason wins.
  status <- rep("counted", length(pc))
  m <- match(pc, lk$pcd)
  ctry <- lk$ctry[m]
  status[is.na(m)] <- "unmatched"
  status[!is.na(ctry) & ctry != "E"] <- "outside_england"
  status[!is.na(m) & (is.na(ctry) | ctry == "E") & is.na(lk$lsoa21cd[m])] <- "unmatched"
  status[is.na(m) & !grepl(postcode_pattern, pc)] <- "invalid"
  status[startsWith(pc, "ZZ99")] <- "no_fixed_abode"
  status[is.na(pc) | pc == ""] <- "missing"
  terminated <- sum(status == "counted" & !lk$live[m], na.rm = TRUE)

  flag_missing <- 0L
  if (!is.null(flag_col)) {
    flag_missing <- sum(is.na(data[[flag_col]]))
  }

  lsoa <- lk$lsoa21cd[m]
  geo <- sf::st_drop_geometry(geo_lsoa)
  area <- if (level == "lsoa") lsoa else geo$msoa21cd[match(lsoa, geo$lsoa21cd)]
  # An English LSOA missing from the bundled boundaries would be a lookup
  # newer than the boundaries; treat as unmatched.
  status[status == "counted" & is.na(area)] <- "unmatched"

  keep <- status == "counted"
  if (!is.null(flag_col)) keep <- keep & !is.na(data[[flag_col]])
  ids <- if (!is.null(id_col)) data[[id_col]] else NULL
  unit <- if (is.null(id_col)) "records" else "patients"

  # Patients appearing in more than one area: counted in each.
  multi_area <- 0L
  if (!is.null(ids)) {
    pairs <- unique(data.frame(id = ids[keep], area = area[keep]))
    multi_area <- length(unique(pairs$id[duplicated(pairs$id)]))
  }

  # Count. `outside` totals the same unit for rows outside England.
  count_unit <- function(sel) {
    if (is.null(ids)) sum(sel) else length(unique(ids[sel]))
  }
  outside_england <- count_unit(status == "outside_england")

  if (is.null(flag_col)) {
    if (is.null(ids)) {
      tab <- table(area[keep])
      out <- data.frame(area_code = names(tab), n = as.integer(tab))
    } else {
      pairs <- unique(data.frame(area = area[keep], id = ids[keep]))
      tab <- table(pairs$area)
      out <- data.frame(area_code = names(tab), n = as.integer(tab))
    }
    small <- is_small(out$n, suppress_below, suppress_zeros)
    out$n[small] <- NA_integer_
  } else {
    fl <- data[[flag_col]]
    if (is.null(ids)) {
      den <- table(area[keep])
      num <- tapply(fl[keep], area[keep], sum)
    } else {
      d <- data.frame(area = area[keep], id = ids[keep], flag = fl[keep])
      per_patient <- stats::aggregate(flag ~ area + id, data = d, FUN = any)
      den <- table(per_patient$area)
      num <- tapply(per_patient$flag, per_patient$area, sum)
    }
    out <- data.frame(
      area_code = names(den),
      numerator = as.integer(num[names(den)]),
      denominator = as.integer(den)
    )
    out$proportion <- out$numerator / out$denominator
    small <- is_small(out$numerator, suppress_below, suppress_zeros) |
      is_small(out$denominator, suppress_below, suppress_zeros) |
      is_small(out$denominator - out$numerator, suppress_below, suppress_zeros)
    out$numerator[small] <- NA_integer_
    out$denominator[small] <- NA_integer_
    out$proportion[small] <- NA_real_
  }
  out$suppressed <- small

  g <- sf::st_drop_geometry(geo_table(level))
  out$area_name <- g[[geo_name_col(level)]][match(out$area_code, g[[geo_code_col(level)]])]
  out <- out[order(out$area_code), c("area_code", "area_name",
                                     setdiff(names(out), c("area_code", "area_name")))]
  rownames(out) <- NULL

  if (!quiet) {
    report_counting(status, terminated, flag_missing, multi_area, unit, level,
                    nrow(out), sum(small))
  }

  if (!is.null(suppress_below) && outside_england > 0 && outside_england < suppress_below) {
    outside_england <- NA_integer_
  }

  out <- tibble::new_tibble(
    out,
    class = "mm_counts",
    level = level,
    unit = unit,
    flag = flag_col,
    outside_england = outside_england,
    suppress_below = suppress_below,
    suppress_zeros = suppress_zeros
  )
  out
}

report_counting <- function(status, terminated, flag_missing, multi_area,
                            unit, level, n_areas, n_suppressed) {
  n <- function(x) fmt_n(sum(status == x))
  total <- length(status)
  counted <- sum(status == "counted")
  bullets <- c(
    "v" = "{fmt_n(counted)} of {n_rows(total)} matched to an {toupper(level)} in England{if (terminated > 0) paste0(' (', fmt_n(terminated), ' using terminated postcodes)') else ''}."
  )
  reasons <- c(
    missing = "missing postcode",
    invalid = "not a valid postcode",
    unmatched = "postcode not found in the lookup",
    no_fixed_abode = "no fixed abode (ZZ99)",
    outside_england = "outside England (counted, not mapped)"
  )
  for (r in names(reasons)) {
    k <- sum(status == r)
    if (k > 0) bullets <- c(bullets, "*" = paste0(n_rows(k), ": ", reasons[[r]], "."))
  }
  if (flag_missing > 0) {
    bullets <- c(bullets, "*" = paste0(n_rows(flag_missing), " left out because the flag is missing."))
  }
  if (multi_area > 0) {
    bullets <- c(bullets, "i" = paste0(fmt_n(multi_area), " patients have postcodes in more than one area and are counted in each."))
  }
  bullets <- c(bullets, "i" = paste0(
    "Counting ", unit, " in ", fmt_n(n_areas), " ", level_label(level), "; ",
    fmt_n(n_suppressed), " suppressed because the numbers are small."
  ))
  cli::cli_inform(bullets)
}

n_rows <- function(k) paste(fmt_n(k), if (k == 1) "row" else "rows")
