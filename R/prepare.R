# Shared preparation for mmm_icb_map() and mmm_icb_plot().
#
# Everything that decides what is shown happens here, so the two kinds of
# map cannot disagree. The order is fixed:
#   1. validate and join to the boundaries;
#   2. suppress, using exact counts;
#   3. calculate rates and proportions from exact counts;
#   4. round counts;
#   5. choose which areas to draw, and total what is left out;
#   6. build scale, colours and labels from the suppressed, rounded values.
# The returned object holds only suppressed, rounded values. Exact counts
# never leave this function.

population_columns <- c(
  population = "pop_total", pop_total = "pop_total",
  pop_0_15 = "pop_0_15", pop_16_64 = "pop_16_64", pop_65_plus = "pop_65_plus"
)
population_labels <- c(
  pop_total = "resident population",
  pop_0_15 = "residents aged 0 to 15",
  pop_16_64 = "residents aged 16 to 64",
  pop_65_plus = "residents aged 65 and over"
)

state_levels <- c("value", "zero", "suppressed", "missing")
state_colours <- c(zero = "#FFFFFF", suppressed = "#9AA0A6", missing = "#E8EDEE")
nhs_ramp <- c("#DCEBF7", "#41B6E6", "#005EB8", "#003087")
outline_colour <- "#425563"

prepare_map <- function(data, value, type, within = NULL, site = NULL,
                        distance = Inf, units = c("km", "mi"), area = NULL,
                        level = NULL, denominator = NULL, per = NULL,
                        scale = c("binned", "continuous"), breaks = "pretty",
                        names = NULL, title = NULL,
                        suppress_below = mmm_default_suppress_below(),
                        round_to = mmm_default_round_to(),
                        suppress_zeros = mmm_default_suppress_zeros(),
                        lookup = NULL, call = rlang::caller_env()) {
  units <- rlang::arg_match0(units[1], c("km", "mi"), arg_nm = "units", error_call = call)
  scale <- rlang::arg_match0(scale[1], c("binned", "continuous"), arg_nm = "scale", error_call = call)
  check_threshold(suppress_below, "suppress_below", call)
  check_threshold(round_to, "round_to", call)
  if (missing(type) || is.null(type)) {
    cli::cli_abort(c(
      "You need to say what kind of values these are, with {.arg type}.",
      "*" = "{.code type = \"count\"}: whole numbers, such as numbers of patients.",
      "*" = "{.code type = \"proportion\"}: between 0 and 1, such as 0.25 for a quarter.",
      "*" = "{.code type = \"percent\"}: between 0 and 100, such as 25 for a quarter.",
      "i" = "The package never guesses, because 0.4 could be a proportion or a percentage."
    ), call = call)
  }
  type <- rlang::arg_match0(type, c("count", "proportion", "percent"), error_call = call)

  # ---- 1. Validate and join ----------------------------------------------
  input <- data
  data <- check_data_frame(data, call)
  from_counts <- "suppressed" %in% base::names(data) && is.logical(data$suppressed)
  unit <- attr(input, "unit") %||% NULL
  outside_england <- attr(input, "outside_england") %||% 0L

  value_col <- column_name(value, data, "value", call)
  if (is.null(value_col)) {
    cli::cli_abort(c(
      "You need to say which column to map, with {.arg value}.",
      "i" = "For example: {.code value = n}."
    ), call = call)
  }
  v <- data[[value_col]]
  if (!is.numeric(v)) {
    cli::cli_abort(c(
      "The {.arg value} column ({.val {value_col}}) must hold numbers.",
      "i" = "It holds {.cls {class(v)}} values."
    ), call = call)
  }
  area_col <- find_area_column(data, area, call)
  codes <- clean_codes(data[[area_col]])
  level <- resolve_level(codes, level, call)
  geo <- geo_table(level)
  geo_codes <- geo[[geo_code_col(level)]]

  dups <- unique(codes[duplicated(codes) & !is.na(codes)])
  if (length(dups)) {
    cli::cli_abort(c(
      "Each area must appear only once, but {fmt_n(length(dups))} area code{?s} appear{?s/} more than once: {show_codes(dups)}.",
      "i" = "Add up the rows for each area first, or use {.fn mmm_count_postcodes}."
    ), call = call)
  }
  unmatched <- !codes %in% geo_codes
  if (any(unmatched)) {
    cli::cli_warn(c(
      "{fmt_n(sum(unmatched))} area code{?s} in your data do{?es/} not match the 2021 {level_label(level)} and {?is/are} left off the map: {show_codes(codes[unmatched])}.",
      "i" = "Check them with {.code mmm_check_areas()}."
    ), call = call)
  }
  keep <- !unmatched
  codes <- codes[keep]
  v <- v[keep]
  data <- data[keep, , drop = FALSE]
  sup <- if (from_counts) data$suppressed else rep(FALSE, length(v))
  sup[is.na(sup)] <- FALSE

  # Value checks by type.
  vv <- v[!is.na(v)]
  if (type == "count") {
    if (any(vv < 0)) cli::cli_abort("Counts cannot be negative. Check the {.arg value} column.", call = call)
    if (any(vv != round(vv))) {
      cli::cli_abort(c(
        "{.code type = \"count\"} needs whole numbers, but some values have decimals.",
        "i" = "If these are rates, give the counts and use {.arg denominator} and {.arg per} instead."
      ), call = call)
    }
  } else if (type == "proportion") {
    if (any(vv < 0 | vv > 1)) {
      cli::cli_abort(c(
        "{.code type = \"proportion\"} needs values between 0 and 1.",
        "i" = "If your values are between 0 and 100, use {.code type = \"percent\"}."
      ), call = call)
    }
  } else if (type == "percent") {
    if (any(vv < 0 | vv > 100)) {
      cli::cli_abort("{.code type = \"percent\"} needs values between 0 and 100.", call = call)
    }
    if (length(vv) && all(vv <= 1)) {
      cli::cli_warn(c(
        "Every value is 1 or less. Are these proportions rather than percentages?",
        "i" = "If 0.25 means a quarter, use {.code type = \"proportion\"}."
      ), call = call)
    }
  }

  # ---- 2. Numerators, denominators and suppression -------------------------
  den_spec <- denominator_spec(denominator, data, call)
  if (den_spec$kind == "column" && den_spec$col == value_col) {
    cli::cli_abort("{.arg denominator} must be a different column from {.arg value}.", call = call)
  }
  pop <- geo[[den_spec$pop_col %||% "pop_total"]][match(codes, geo_codes)]
  den_col_vals <- if (den_spec$kind == "column") data[[den_spec$col]] else NULL

  num <- den <- NULL
  den_is_population <- den_spec$kind == "population"
  if (type == "count") {
    num <- v
    if (den_spec$kind == "column") den <- den_col_vals
    if (den_is_population) den <- pop
  } else {
    if (from_counts && all(c("numerator", "denominator") %in% base::names(data)) &&
        den_spec$kind == "none") {
      num <- data$numerator
      den <- data$denominator
    } else if (den_spec$kind == "column") {
      den <- den_col_vals
      num <- round(as_proportion(v, type) * den)
    } else if (den_is_population) {
      den <- pop
      num <- round(as_proportion(v, type) * den)
    } else if (!from_counts) {
      cli::cli_warn(c(
        "Small numbers cannot be suppressed: only a {type} was given, not the counts behind it.",
        "i" = "Give the column of denominators with {.code denominator = my_column} so small numbers can be hidden.",
        "i" = "Otherwise, check with your information governance team before sharing this map."
      ), call = call)
    }
  }
  if (!is.null(num)) {
    sup <- sup | is_small(num, suppress_below, suppress_zeros)
  }
  if (!is.null(den) && !den_is_population) {
    sup <- sup | is_small(den, suppress_below, suppress_zeros) |
      is_small(den - num, suppress_below, suppress_zeros)
  }
  if (!is.null(den)) {
    bad_den <- !sup & !is.na(den) & den <= 0
    if (any(bad_den)) {
      cli::cli_warn("{fmt_n(sum(bad_den))} area{?s} ha{?s/ve} a denominator of zero and {?is/are} shown as missing.", call = call)
      v[bad_den] <- NA
      if (!is.null(num)) num[bad_den] <- NA
    }
  }

  # ---- 3. Rates and proportions from exact counts --------------------------
  # `shown` is the value displayed: a count, a percentage or a rate per `per`.
  if (type == "count" && !is.null(den)) {
    shown <- num / den * (per %||% 100)
    measure <- if (is.null(per)) "percent" else "rate"
  } else if (type == "count") {
    shown <- num
    measure <- "count"
  } else {
    shown <- as_proportion(v, type) * 100
    measure <- "percent"
  }
  if (!is.null(per) && (is.null(den) || type != "count")) {
    cli::cli_abort(c(
      "{.arg per} only works with {.code type = \"count\"} and a {.arg denominator}.",
      "i" = "For example: {.code type = \"count\", denominator = population, per = 1000}."
    ), call = call)
  }

  # ---- 4. Suppress and round -------------------------------------------------
  # Exact counts are kept only for step 5 (totalling what is left out),
  # and only that rounded total leaves this function.
  exact_unit_count <- if (!is.null(den) && !den_is_population && type != "count") den else num

  # A true zero, judged before rounding (a count of 2 rounding to 0 is not).
  exact_zero <- !sup & !is.na(shown) & shown == 0

  shown[sup] <- NA
  num_out <- if (is.null(num)) NULL else round_to_nearest(ifelse(sup, NA, num), round_to)
  den_out <- if (is.null(den)) NULL else if (den_is_population) ifelse(sup, NA, den) else round_to_nearest(ifelse(sup, NA, den), round_to)
  if (measure == "count") shown <- num_out
  shown_dp <- if (measure == "count") 0 else 1
  shown <- round(shown, shown_dp)

  # ---- 5. Which areas to draw ----------------------------------------------
  nhs <- if (!is.null(within)) resolve_within(within, call) else NULL
  site_pt <- resolve_site(site, lookup, call)
  if (is.finite(distance)) {
    if (!is.numeric(distance) || length(distance) != 1 || distance <= 0) {
      cli::cli_abort("{.arg distance} must be a single positive number, such as {.code distance = 30}.", call = call)
    }
    if (is.null(site_pt)) {
      cli::cli_abort(c(
        "To use {.arg distance}, say where to measure from with {.arg site}.",
        "i" = "For example: {.code site = \"NG5 1PB\", distance = 30}."
      ), call = call)
    }
  }
  geo_df <- sf::st_drop_geometry(geo)
  draw <- rep(TRUE, nrow(geo))
  if (!is.null(nhs)) draw <- draw & in_nhs_area(geo_df, nhs)
  if (is.finite(distance)) {
    d_m <- sqrt((geo_df$ctr_e - site_pt$east)^2 + (geo_df$ctr_n - site_pt$north)^2)
    d <- d_m / if (units == "km") 1000 else 1609.344
    draw <- draw & d <= distance
  }
  if (is.null(nhs) && !is.finite(distance)) {
    draw <- geo_codes %in% codes
  }
  if (!any(draw)) {
    cli::cli_abort(c(
      "There are no areas to draw.",
      "i" = if (is.finite(distance)) "Try a larger {.arg distance}, or check {.arg site}." else "Check {.arg within} and your area codes."
    ), call = call)
  }

  # Total of what is left out. Exact counts, but only the suppressed and
  # rounded total is kept.
  left_out <- !codes %in% geo_codes[draw]
  excluded <- NULL
  if (!is.null(exact_unit_count)) {
    ex_vals <- exact_unit_count[left_out]
    ex_sup <- sup[left_out]
    total <- sum(ex_vals[!ex_sup], na.rm = TRUE)
    excluded <- list(
      total = total,
      partial = any(ex_sup | is.na(ex_vals)),
      any = any(left_out)
    )
  }

  # ---- 6. Build the drawn table --------------------------------------------
  out <- geo[draw, c(geo_code_col(level), geo_name_col(level))]
  base::names(out)[1:2] <- c("area_code", "area_name")
  out <- out[order(out$area_code), ]
  idx <- match(out$area_code, codes)
  present <- !is.na(idx)

  out$value <- shown[idx]
  out$numerator <- if (!is.null(num_out) && measure != "count") num_out[idx] else NA_real_
  out$denominator <- if (!is.null(den_out) && measure != "count") den_out[idx] else NA_real_
  state <- ifelse(!present, "missing",
           ifelse(sup[idx], "suppressed",
           ifelse(is.na(out$value), "missing",
           ifelse(exact_zero[idx], "zero", "value"))))
  # Areas absent from mmm_count_postcodes() output had no records: a true zero.
  if (from_counts && type == "count") {
    absent_zero <- !present
    state[absent_zero] <- if (suppress_zeros) "suppressed" else "zero"
    out$value[absent_zero & !suppress_zeros] <- 0
  }
  if (!from_counts) state[!present] <- "missing"
  out$state <- factor(state, levels = state_levels)
  out$value[out$state %in% c("suppressed", "missing")] <- NA
  out$numerator[out$state %in% c("suppressed", "missing")] <- NA
  out$denominator[out$state %in% c("suppressed", "missing")] <- NA

  # Alternative names.
  if (!is.null(names)) out$area_name <- apply_names(out$area_code, out$area_name, names, call)

  # ---- Scale -------------------------------------------------------------
  vals <- out$value[out$state == "value"]
  fmt <- value_formatter(measure, per)
  sc <- build_scale(vals, scale, breaks, fmt, measure, call,
                    legend_fmt = legend_formatter(measure))
  fill <- rep(NA_character_, nrow(out))
  is_val <- out$state == "value"
  fill[is_val] <- sc$colour(out$value[is_val])
  fill[!is_val] <- state_colours[as.character(out$state[!is_val])]
  out$fill <- fill
  if (scale == "binned") {
    out$bin <- factor(NA, levels = sc$labels)
    out$bin[is_val] <- sc$bin(out$value[is_val])
  }

  # ---- Labels ------------------------------------------------------------
  unit_word <- unit %||% "records"
  sup_text <- if (is.null(suppress_below)) "Suppressed" else paste0("Suppressed (fewer than ", suppress_below, ")")
  value_text <- ifelse(
    out$state == "suppressed", sup_text,
    ifelse(out$state == "missing", "No data", fmt(ifelse(is.na(out$value), 0, out$value)))
  )
  if (measure == "count" && !is.null(unit)) {
    is_num <- out$state %in% c("value", "zero")
    value_text[is_num] <- paste(value_text[is_num], unit)
  }
  if (measure != "count") {
    has_nd <- out$state %in% c("value", "zero") & !is.na(out$numerator) & !is.na(out$denominator)
    value_text[has_nd] <- paste0(value_text[has_nd], " (", fmt_n(out$numerator[has_nd]),
                                 " / ", fmt_n(out$denominator[has_nd]), ")")
  }
  out$label_text <- value_text
  out$label_html <- paste0(
    "<strong>", htmltools::htmlEscape(out$area_name), "</strong><br>",
    htmltools::htmlEscape(out$area_code), "<br>", htmltools::htmlEscape(value_text)
  )

  # ---- Text ----------------------------------------------------------------
  legend_title <- legend_title_for(measure, per, unit, den_spec,
                                   flag = if (from_counts) attr(input, "flag") else NULL)
  notes <- c(
    excluded_note(excluded, nhs, distance, units, site_pt, unit, suppress_below, round_to),
    outside_england_note(outside_england, unit, suppress_below, round_to)
  )
  footnotes <- c(
    disclosure_note(suppress_below, round_to, suppress_zeros),
    paste0("Boundaries: ", level_label(level), " (2021); ", vintage$nhs_label,
           if (den_is_population) "; population mid-2025" else "", ".")
  )
  if (is.null(title)) {
    title <- paste0(
      legend_title, " by ", toupper(level),
      if (!is.null(nhs)) paste0(", ", nhs$name) else "",
      if (is.finite(distance)) paste0(", within ", fmt_n(distance), " ", units, " of ", site_pt$label) else ""
    )
  }

  outline <- NULL
  if (!is.null(nhs)) {
    outline <- sf::st_union(geo[in_nhs_area(geo_df, nhs), ])
  }

  structure(list(
    areas = out,
    level = level,
    measure = measure,
    scale = sc,
    scale_type = scale,
    legend_title = legend_title,
    title = title,
    notes = notes[nzchar(notes)],
    footnotes = footnotes,
    attribution = attribution_text(den_is_population),
    outline = outline,
    site = site_pt,
    formatter = fmt,
    suppress_text = sup_text
  ), class = "mm_prepared")
}

as_proportion <- function(v, type) if (type == "percent") v / 100 else v

denominator_spec <- function(quo, data, call) {
  if (rlang::quo_is_null(quo) || rlang::quo_is_missing(quo)) return(list(kind = "none"))
  expr <- rlang::quo_get_expr(quo)
  name <- if (is.character(expr) && length(expr) == 1) expr else if (rlang::is_symbol(expr)) rlang::as_string(expr) else NULL
  if (!is.null(name) && !name %in% base::names(data) && name %in% base::names(population_columns)) {
    return(list(kind = "population", pop_col = population_columns[[name]]))
  }
  col <- column_name(quo, data, "denominator", call)
  if (!is.numeric(data[[col]])) {
    cli::cli_abort("The {.arg denominator} column ({.val {col}}) must hold numbers.", call = call)
  }
  list(kind = "column", col = col)
}

apply_names <- function(codes, current, names, call) {
  if (is.data.frame(names)) {
    if (ncol(names) < 2) {
      cli::cli_abort("{.arg names} must have two columns: area code, then name.", call = call)
    }
    lookup <- stats::setNames(as.character(names[[2]]), clean_codes(names[[1]]))
  } else if (is.character(names) && !is.null(base::names(names))) {
    lookup <- stats::setNames(names, clean_codes(base::names(names)))
  } else {
    cli::cli_abort(c(
      "{.arg names} must be a data frame (area code, name) or a named vector.",
      "i" = "For example: {.code names = c(E02002890 = \"City Centre\")}."
    ), call = call)
  }
  out <- unname(lookup[codes])
  ifelse(is.na(out), current, out)
}

# Legend labels: the legend title carries the unit, so rates show numbers
# only, and needless decimals are dropped.
legend_formatter <- function(measure) {
  function(x) {
    dp <- if (measure == "count" || all(abs(x - round(x)) < 1e-9)) 0 else 1
    out <- formatC(x, format = "f", digits = dp, big.mark = ",")
    if (measure == "percent") paste0(out, "%") else out
  }
}

value_formatter <- function(measure, per) {
  switch(measure,
    count = function(x) fmt_n(round(x)),
    percent = function(x) paste0(formatC(x, format = "f", digits = 1, big.mark = ","), "%"),
    rate = function(x) paste0(formatC(x, format = "f", digits = 1, big.mark = ","), " per ", fmt_n(per))
  )
}

legend_title_for <- function(measure, per, unit, den_spec, flag = NULL) {
  who <- if (den_spec$kind == "population") population_labels[[den_spec$pop_col]] else NULL
  if (measure == "percent" && is.null(who) && !is.null(flag)) {
    return(paste0("Percentage of ", unit %||% "records", " with ", flag))
  }
  switch(measure,
    count = if (is.null(unit)) "Count" else paste0("Number of ", unit),
    percent = if (is.null(who)) "Percentage" else paste0("Percentage of ", who),
    rate = paste0("Rate per ", fmt_n(per), if (is.null(who)) "" else paste0(" ", who))
  )
}

build_scale <- function(vals, scale, breaks, fmt, measure, call, legend_fmt = NULL) {
  if (!length(vals)) {
    return(list(colour = function(x) character(0), labels = character(0),
                colours = character(0), bin = function(x) factor(character(0)),
                limits = NULL))
  }
  if (scale == "continuous") {
    lims <- range(vals)
    if (lims[1] == lims[2]) lims <- lims + c(-0.5, 0.5)
    pal <- scales::col_numeric(nhs_ramp, domain = lims)
    return(list(colour = pal, limits = lims, ramp = nhs_ramp, labels = NULL))
  }
  brks <- make_breaks(vals, breaks, call)
  n_bins <- length(brks) - 1
  cols <- grDevices::colorRampPalette(nhs_ramp)(max(n_bins, 2))
  if (n_bins == 1) cols <- cols[2]
  labels <- paste(fmt(brks[-length(brks)]), "to", fmt(brks[-1]))
  if (!is.null(legend_fmt)) {
    labels <- paste(legend_fmt(brks[-length(brks)]), "to", legend_fmt(brks[-1]))
  }
  bin <- function(x) {
    i <- findInterval(x, brks, rightmost.closed = TRUE, all.inside = TRUE)
    factor(labels[i], levels = labels)
  }
  list(
    colour = function(x) cols[as.integer(bin(x))],
    labels = labels, colours = cols, breaks = brks, bin = bin
  )
}

make_breaks <- function(vals, breaks, call) {
  rng <- range(vals)
  if (is.numeric(breaks)) {
    brks <- sort(unique(breaks))
    if (length(brks) < 2) cli::cli_abort("{.arg breaks} needs at least two numbers.", call = call)
    brks[1] <- min(brks[1], rng[1])
    brks[length(brks)] <- max(brks[length(brks)], rng[2])
    return(brks)
  }
  breaks <- rlang::arg_match0(breaks, c("pretty", "quantile"), error_call = call)
  if (rng[1] == rng[2]) return(c(rng[1], rng[1] + max(1, abs(rng[1]) * 0.1)))
  if (breaks == "pretty") {
    brks <- pretty(rng, n = 5)
  } else {
    q <- unique(stats::quantile(vals, probs = seq(0, 1, 0.2), names = FALSE))
    brks <- unique(signif(q, 2))
    brks[1] <- min(brks[1], rng[1])
    brks[length(brks)] <- max(brks[length(brks)], rng[2])
    if (length(brks) < 2) brks <- pretty(rng, n = 5)
  }
  brks
}

# "How many were left out" text, itself suppressed and rounded.
safe_total_text <- function(total, partial, suppress_below, round_to) {
  if (!partial && total == 0) return(NULL)
  small <- !is.null(suppress_below) && total < suppress_below
  if (!partial) {
    if (small) return(paste0("fewer than ", suppress_below))
    return(fmt_n(round_to_nearest(total, round_to)))
  }
  # Some of the total is in suppressed areas, so only a lower bound is known.
  # Round down so "at least" stays true.
  if (small) return("some")
  shown <- if (is.null(round_to)) total else floor(total / round_to) * round_to
  paste0("at least ", fmt_n(shown))
}

excluded_note <- function(excluded, nhs, distance, units, site_pt, unit,
                          suppress_below, round_to) {
  if (is.null(excluded) || !excluded$any) return("")
  where <- c(
    if (!is.null(nhs)) paste0("outside ", nhs$name),
    if (is.finite(distance)) paste0("more than ", fmt_n(distance), " ", units, " from ", site_pt$label)
  )
  if (!length(where)) return("")
  n <- safe_total_text(excluded$total, excluded$partial, suppress_below, round_to)
  if (is.null(n)) return("")
  paste0(upper_first(n), " ", unit %||% "counted", " ", paste(where, collapse = " or "), " not shown.")
}

outside_england_note <- function(outside, unit, suppress_below, round_to) {
  if (is.null(outside) || identical(outside, 0L) || identical(outside, 0)) return("")
  n <- if (is.na(outside)) paste0("fewer than ", suppress_below %||% 1) else fmt_n(round_to_nearest(outside, round_to))
  paste0(upper_first(n), " ", unit %||% "counted", " outside England not shown.")
}

disclosure_note <- function(suppress_below, round_to, suppress_zeros) {
  parts <- c(
    if (!is.null(suppress_below)) paste0("counts below ", suppress_below, if (suppress_zeros) " (including zero)" else "", " suppressed"),
    if (!is.null(round_to)) paste0("counts rounded to the nearest ", round_to)
  )
  if (!length(parts)) return("No suppression or rounding applied.")
  paste0(upper_first(paste(parts, collapse = "; ")), ".")
}

attribution_text <- function(population) {
  paste0(
    "Contains OS data \u00a9 Crown copyright and database right 2026. ",
    "Source: Office for National Statistics, Open Government Licence v3.0. ",
    "MSOA names: House of Commons Library, Open Parliament Licence v3.0."
  )
}

upper_first <- function(x) paste0(toupper(substr(x, 1, 1)), substr(x, 2, nchar(x)))

# Site: a postcode (needs the lookup) or c(longitude, latitude).
resolve_site <- function(site, lookup, call) {
  if (is.null(site)) return(NULL)
  label <- base::names(site)[1]
  if (is.numeric(site)) {
    if (length(site) != 2 || site[1] < -10 || site[1] > 3 || site[2] < 49 || site[2] > 61) {
      cli::cli_abort(c(
        "A numeric {.arg site} must be longitude then latitude, in England.",
        "i" = "For example: {.code site = c(-1.16, 52.99)}."
      ), call = call)
    }
    pt <- sf::st_transform(sf::st_sfc(sf::st_point(unname(site)), crs = 4326), 27700)
    xy <- sf::st_coordinates(pt)
    return(list(east = xy[1, 1], north = xy[1, 2],
                label = if (is.null(label) || !nzchar(label)) "the site" else label))
  }
  if (!is.character(site) || length(site) != 1) {
    cli::cli_abort(c(
      "{.arg site} must be one postcode, in quotes, or longitude and latitude.",
      "i" = "For example: {.code site = \"NG5 1PB\"} or {.code site = c(-1.16, 52.99)}."
    ), call = call)
  }
  lk <- get_lookup(lookup, call)
  i <- match(mmm_normalise_postcode(site), lk$pcd)
  if (is.na(i) || is.na(lk$east[i])) {
    cli::cli_abort(c(
      "The {.arg site} postcode was not found in the postcode lookup.",
      "i" = "Check it, or give longitude and latitude instead: {.code site = c(-1.16, 52.99)}."
    ), call = call)
  }
  list(east = lk$east[i], north = lk$north[i],
       label = if (is.null(label) || !nzchar(label)) "the site" else label)
}
