#' List ICB and sub-ICB codes
#'
#' Shows the ICBs and sub-ICB locations you can map, with their ODS codes
#' (such as `"QT1"`) and ONS codes (such as `"E54000060"`). Either code can
#' be given to `within` in [mmm_icb_map()] and [mmm_icb_plot()].
#'
#' @param search Optional text to search for in the names, such as
#'   `"Nottingham"`. Case does not matter.
#' @return A data frame with columns `type` (`"icb"` or `"sicbl"`),
#'   `ods_code`, `ons_code`, `name`, and `icb_ons_code` (the ICB a sub-ICB
#'   belongs to).
#' @export
#' @examples
#' mmm_icb_codes("Nottingham")
mmm_icb_codes <- function(search = NULL) {
  out <- nhs_areas[c("type", "ods_code", "ons_code", "name", "icb26cd")]
  names(out)[5] <- "icb_ons_code"
  if (!is.null(search)) {
    out <- out[grepl(search, out$name, ignore.case = TRUE, fixed = FALSE), ]
  }
  rownames(out) <- NULL
  out
}

# Look up an ICB or sub-ICB from an ODS or ONS code.
resolve_within <- function(within, call = rlang::caller_env()) {
  if (!is.character(within) || length(within) != 1 || is.na(within)) {
    cli::cli_abort(c(
      "{.arg within} must be one ICB or sub-ICB code, in quotes.",
      "i" = "For example: {.code within = \"QT1\"}. Use {.code mmm_icb_codes()} to find codes."
    ), call = call)
  }
  key <- toupper(trimws(within))
  hit <- which(toupper(nhs_areas$ods_code) == key | nhs_areas$ons_code == key)
  if (!length(hit)) {
    cli::cli_abort(c(
      "{.val {within}} is not an ICB or sub-ICB code in the April 2026 boundaries.",
      "i" = "Use {.code mmm_icb_codes()} to list codes, or {.code mmm_icb_codes(\"part of a name\")} to search.",
      "i" = "Some ICBs were merged or created on 1 April 2026, so older codes may no longer exist."
    ), call = call)
  }
  as.list(nhs_areas[hit, ])
}

# Which rows of the area table fall within an ICB or sub-ICB.
in_nhs_area <- function(geo, nhs) {
  if (nhs$type == "icb") geo$icb26cd == nhs$ons_code else geo$sicbl26cd == nhs$ons_code
}

#' Get the map boundaries
#'
#' Returns the LSOA or MSOA boundaries this package uses, as a plain `sf`
#' object, for your own maps or analysis.
#'
#' Boundaries are the ONS December 2021 LSOAs and MSOAs, super generalised
#' and clipped to the coastline. Each area's ICB and sub-ICB is from the ONS
#' April 2026 lookup. The 22 MSOAs that cross a sub-ICB boundary are
#' assigned wholly to the sub-ICB holding most of their population, and
#' marked in `crosses_boundary`.
#'
#' Coordinates are British National Grid (EPSG:27700). Use
#' `sf::st_transform(x, 4326)` for longitude and latitude.
#'
#' @param within Optional ICB or sub-ICB code to keep only its areas. See
#'   [mmm_icb_codes()].
#' @param level `"msoa"` (default) or `"lsoa"`.
#' @return An `sf` data frame with one row per area: code, friendly name,
#'   sub-ICB and ICB codes, area centre (`ctr_e`, `ctr_n`), and mid-2025
#'   resident population in total and by broad age band.
#' @export
#' @examples
#' notts <- mmm_icb_boundaries("QT1")
#' nrow(notts)
mmm_icb_boundaries <- function(within = NULL, level = c("msoa", "lsoa")) {
  level <- rlang::arg_match(level)
  geo <- geo_table(level)
  if (!is.null(within)) {
    nhs <- resolve_within(within)
    geo <- geo[in_nhs_area(geo, nhs), ]
  }
  rownames(geo) <- NULL
  geo
}

#' Check area codes before mapping
#'
#' Checks that the area codes in your data are 2021 LSOA or MSOA codes that
#' this package can map, and that none appears twice.
#'
#' @param data A data frame with one row per area.
#' @param area The column holding area codes. If not given, the package
#'   looks for a column of codes starting `E01` (LSOAs) or `E02` (MSOAs).
#' @param level `"lsoa"` or `"msoa"`. If not given, worked out from the codes.
#' @return Invisibly, a list with `level`, `matched`, `unmatched` and
#'   `duplicated` codes. A summary is printed.
#' @export
#' @examples
#' d <- data.frame(code = c("E02002890", "E02002890", "E02999999"))
#' mmm_check_areas(d, area = code)
mmm_check_areas <- function(data, area = NULL, level = NULL) {
  data <- check_data_frame(data)
  area_col <- find_area_column(data, rlang::enquo(area))
  codes <- clean_codes(data[[area_col]])
  level <- resolve_level(codes, level)
  known <- sf::st_drop_geometry(geo_table(level))[[geo_code_col(level)]]
  dups <- unique(codes[duplicated(codes) & !is.na(codes)])
  unmatched <- unique(codes[!codes %in% known])
  matched <- unique(codes[codes %in% known])
  bullets <- c(
    "v" = paste0(fmt_n(length(matched)), " ", level_label(level), " codes match the 2021 boundaries."),
    if (length(unmatched)) c("x" = paste0(fmt_n(length(unmatched)), " codes do not match: ", show_codes(unmatched), ".")),
    if (length(dups)) c("x" = paste0(fmt_n(length(dups)), " codes appear more than once: ", show_codes(dups), "."))
  )
  if (!length(unmatched) && !length(dups)) bullets <- c(bullets, "v" = "No problems found.")
  cli::cli_inform(bullets)
  invisible(list(level = level, matched = matched, unmatched = unmatched, duplicated = dups))
}

clean_codes <- function(x) toupper(trimws(as.character(x)))

# Show at most 10 codes. Area codes are public, not patient data.
show_codes <- function(x, n = 10) {
  x <- ifelse(is.na(x), "(missing)", x)
  shown <- paste(utils::head(x, n), collapse = ", ")
  if (length(x) > n) shown <- paste0(shown, ", and ", fmt_n(length(x) - n), " more")
  shown
}

find_area_column <- function(data, quo, call = rlang::caller_env()) {
  col <- column_name(quo, data, "area", call = call)
  if (!is.null(col)) return(col)
  if ("area_code" %in% names(data)) return("area_code")
  for (nm in names(data)) {
    x <- data[[nm]]
    if (is.character(x) || is.factor(x)) {
      x <- clean_codes(x)
      if (mean(grepl("^E0[12][0-9]{6}$", x[!is.na(x)])) > 0.5) return(nm)
    }
  }
  cli::cli_abort(c(
    "Cannot find a column of LSOA or MSOA codes in your data.",
    "i" = "Codes look like {.val E01012345} (LSOA) or {.val E02001234} (MSOA).",
    "i" = "Say which column holds them with {.code area = my_column}."
  ), call = call)
}

resolve_level <- function(codes, level = NULL, call = rlang::caller_env()) {
  prefixes <- unique(substr(codes[grepl("^E0[12]", codes)], 1, 3))
  guessed <- if (identical(prefixes, "E01")) "lsoa" else if (identical(prefixes, "E02")) "msoa" else NULL
  if (length(prefixes) > 1) {
    cli::cli_abort(c(
      "Your data mixes LSOA codes (starting E01) and MSOA codes (starting E02).",
      "i" = "Map one level at a time."
    ), call = call)
  }
  if (!is.null(level)) {
    level <- rlang::arg_match0(level, c("msoa", "lsoa"), error_call = call)
    if (!is.null(guessed) && guessed != level) {
      cli::cli_abort(c(
        "You set {.code level = \"{level}\"}, but the codes look like {level_label(guessed)}.",
        "i" = "LSOA codes start E01 and MSOA codes start E02."
      ), call = call)
    }
    return(level)
  }
  if (is.null(guessed)) {
    cli::cli_abort(c(
      "Cannot tell whether these are LSOA or MSOA codes.",
      "i" = "LSOA codes start E01 and MSOA codes start E02. Check the {.arg area} column."
    ), call = call)
  }
  guessed
}
