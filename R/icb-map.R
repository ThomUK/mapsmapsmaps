#' Interactive map of an ICB or sub-ICB
#'
#' Draws an interactive map, shaded by LSOA or MSOA, that you can zoom and
#' hover over. Use it in RStudio, R Markdown and Quarto, or save it as a web
#' page with [htmlwidgets::saveWidget()]. For Word, PowerPoint or PDF, use
#' [mmm_icb_plot()] instead: it takes exactly the same arguments.
#'
#' @param data A data frame with one row per area: either the output of
#'   [mmm_count_postcodes()], or your own table with a column of 2021 LSOA codes
#'   (starting `E01`) or MSOA codes (starting `E02`) and a column of values,
#'   for example:
#'
#'   ```
#'   msoa_code  dna  booked
#'   E02002868   35     425
#'   E02002869   41     398
#'   ```
#'
#'   Each area may appear only once. Areas missing from the table are shown
#'   as "no data".
#' @param value The column to map, such as `n`.
#' @param type What kind of numbers `value` holds. Required, because the
#'   package will not guess:
#'   * `"count"`: whole numbers, such as numbers of patients. Raw counts
#'     mostly show where people live, so consider a `denominator`.
#'   * `"proportion"`: between 0 and 1. Shown as a percentage.
#'   * `"percent"`: between 0 and 100.
#' @param within Optional ICB or sub-ICB to map, as an ODS code (such as
#'   `"QT1"`) or ONS code (such as `"E54000060"`). Every area inside it is
#'   drawn, and the number left outside is noted on the map. Use
#'   [mmm_icb_codes()] to find codes. If `NULL`, every area in your data is
#'   drawn.
#' @param site Optional place to measure `distance` from: a postcode such as
#'   `"NG5 1PB"`, or longitude and latitude such as `c(-1.16, 52.99)`. Name
#'   it to label the map, such as `c("City Hospital" = "NG5 1PB")` or
#'   `c("City Hospital" = -1.16, 52.99)`. A
#'   postcode needs the postcode lookup; see [mmm_download_postcode_lookup()].
#' @param distance Only draw areas whose centre is within this straight-line
#'   distance of `site`. The default, `Inf`, draws all. Combines with
#'   `within`: an area must meet both.
#' @param units Units for `distance`: `"km"` (default) or `"mi"` (miles).
#' @param area The column holding area codes. Usually found automatically.
#' @param level `"lsoa"` or `"msoa"`. Usually worked out from the codes.
#' @param denominator Optional denominator to turn counts into a percentage
#'   or rate. Either a column in your data, or the resident population
#'   (mid-2025): `population`, `pop_0_15`, `pop_16_64` or `pop_65_plus`.
#' @param per With a `denominator`, show a rate per this many, such as
#'   `per = 1000`. Without `per`, a percentage is shown.
#' @param boundaries Boundary vintage. Only `"2026-04"` (ICBs and sub-ICBs
#'   as at April 2026) is available.
#' @param scale `"binned"` (default) for a few colour bands, or
#'   `"continuous"` for a smooth colour range.
#' @param breaks For binned maps: `"pretty"` (default) for round numbers,
#'   `"quantile"` for bands holding similar numbers of areas, or your own
#'   numbers, such as `c(0, 10, 20, 50)`.
#' @param names Optional alternative area names: a data frame with area code
#'   then name, or a named vector such as `c(E02002890 = "City Centre")`.
#' @param title Optional title. If `NULL`, one is written for you.
#' @param basemap Show a background street map? Default `FALSE`. A basemap
#'   needs internet access, may be blocked on NHS networks, and tells the
#'   map provider which area is being viewed.
#' @param suppress_below,round_to,suppress_zeros Disclosure control. See
#'   [disclosure] for the defaults and how to change them.
#' @param lookup Postcode lookup for a `site` postcode. See
#'   [mmm_count_postcodes()].
#'
#' @return A leaflet map.
#'
#' @section What is shown:
#' Small counts are suppressed and all counts rounded *before* anything is
#' drawn. Saved map files carry their data, so values hidden only by colour
#' would still be readable; this package never puts them there. Areas are
#' shown in one of three ways besides their value: **zero**, **suppressed**
#' (too few to show) and **no data** (missing from your table).
#'
#' Percentages and rates are worked out from exact counts and then the
#' counts are rounded, so the counts shown in labels may not divide to give
#' exactly the percentage shown.
#'
#' @section Interpreting maps of one provider's data:
#' If your data come from one trust, the map partly shows that trust's
#' catchment. A low rate in an area may mean its residents go to another
#' provider, not that they are healthier.
#'
#' @export
#' @examples
#' # Made-up appointments, counted by MSOA
#' patients <- mmm_count_postcodes(example_appointments, postcode, id = patient_id,
#'                             lookup = example_lookup)
#' mmm_icb_map(patients, value = n, type = "count", within = "QT1",
#'         denominator = population, per = 1000)
#'
#' # DNA rate per booked appointment
#' dna <- mmm_count_postcodes(example_appointments, postcode, flag = dna,
#'                        lookup = example_lookup)
#' mmm_icb_map(dna, value = proportion, type = "proportion", within = "QT1")
mmm_icb_map <- function(data, value, type, within = NULL, site = NULL,
                    distance = Inf, units = c("km", "mi"), area = NULL,
                    level = NULL, denominator = NULL, per = NULL,
                    boundaries = "2026-04",
                    scale = c("binned", "continuous"), breaks = "pretty",
                    names = NULL, title = NULL, basemap = FALSE,
                    suppress_below = mmm_default_suppress_below(),
                    round_to = mmm_default_round_to(),
                    suppress_zeros = mmm_default_suppress_zeros(),
                    lookup = NULL) {
  check_boundaries(boundaries)
  prep <- prepare_map(
    data, rlang::enquo(value), type,
    within = within, site = site, distance = distance, units = units,
    area = rlang::enquo(area), level = level,
    denominator = rlang::enquo(denominator), per = per,
    scale = scale, breaks = breaks, names = names, title = title,
    suppress_below = suppress_below, round_to = round_to,
    suppress_zeros = suppress_zeros, lookup = lookup
  )
  draw_leaflet(prep, basemap)
}

#' Static map of an ICB or sub-ICB
#'
#' Draws the same map as [mmm_icb_map()], as a ggplot2 chart for Word,
#' PowerPoint and PDF. It takes the same arguments, and the two always agree
#' because they share one preparation step. Save it with
#' [ggplot2::ggsave()], for example
#' `ggsave("map.png", width = 8, height = 8)`.
#'
#' Areas left out (outside `within`, beyond `distance`, or outside England)
#' are counted in the subtitle.
#'
#' @inheritParams mmm_icb_map
#' @return A ggplot2 object.
#' @inheritSection mmm_icb_map What is shown
#' @inheritSection mmm_icb_map Interpreting maps of one provider's data
#' @export
#' @examples
#' patients <- mmm_count_postcodes(example_appointments, postcode, id = patient_id,
#'                             lookup = example_lookup)
#' mmm_icb_plot(patients, value = n, type = "count", within = "QT1",
#'          denominator = population, per = 1000)
#'
#' # Patients within 15 km of Nottingham City Hospital
#' mmm_icb_plot(patients, value = n, type = "count",
#'          site = c("City Hospital" = "NG5 1PB"), distance = 15,
#'          lookup = example_lookup)
mmm_icb_plot <- function(data, value, type, within = NULL, site = NULL,
                     distance = Inf, units = c("km", "mi"), area = NULL,
                     level = NULL, denominator = NULL, per = NULL,
                     boundaries = "2026-04",
                     scale = c("binned", "continuous"), breaks = "pretty",
                     names = NULL, title = NULL,
                     suppress_below = mmm_default_suppress_below(),
                     round_to = mmm_default_round_to(),
                     suppress_zeros = mmm_default_suppress_zeros(),
                     lookup = NULL) {
  check_boundaries(boundaries)
  prep <- prepare_map(
    data, rlang::enquo(value), type,
    within = within, site = site, distance = distance, units = units,
    area = rlang::enquo(area), level = level,
    denominator = rlang::enquo(denominator), per = per,
    scale = scale, breaks = breaks, names = names, title = title,
    suppress_below = suppress_below, round_to = round_to,
    suppress_zeros = suppress_zeros, lookup = lookup
  )
  draw_ggplot(prep)
}

check_boundaries <- function(boundaries, call = rlang::caller_env()) {
  if (!identical(boundaries, vintage$nhs)) {
    cli::cli_abort(c(
      "Only the April 2026 ICB and sub-ICB boundaries are available.",
      "i" = "Use {.code boundaries = \"2026-04\"}, or leave it out."
    ), call = call)
  }
}

# Legend entries for states that appear on the map.
state_legend <- function(prep) {
  present <- intersect(c("zero", "suppressed", "missing"), as.character(prep$areas$state))
  labels <- c(zero = "Zero", suppressed = prep$suppress_text, missing = "No data")
  list(labels = unname(labels[present]), colours = unname(state_colours[present]))
}

draw_leaflet <- function(prep, basemap = FALSE) {
  # Only these columns go into the widget: no counts beyond the label text.
  a <- sf::st_transform(prep$areas[c("fill", "label_html")], 4326)
  m <- leaflet::leaflet(options = leaflet::leafletOptions(zoomSnap = 0.25))
  if (isTRUE(basemap)) m <- leaflet::addTiles(m)
  m <- leaflet::addPolygons(
    m, data = a, fillColor = a$fill, fillOpacity = 0.85,
    color = "#FFFFFF", weight = 0.6, opacity = 1,
    label = lapply(a$label_html, htmltools::HTML),
    highlightOptions = leaflet::highlightOptions(weight = 2.5, color = "#212B32", bringToFront = TRUE)
  )
  if (!is.null(prep$outline)) {
    m <- leaflet::addPolylines(m, data = sf::st_transform(prep$outline, 4326),
                               color = outline_colour, weight = 2, opacity = 1)
  }
  if (!is.null(prep$site)) {
    pt <- sf::st_transform(sf::st_sfc(sf::st_point(c(prep$site$east, prep$site$north)), crs = 27700), 4326)
    xy <- sf::st_coordinates(pt)
    m <- leaflet::addCircleMarkers(m, lng = xy[1, 1], lat = xy[1, 2], radius = 6,
                                   color = "#212B32", fillColor = "#FFB81C", fillOpacity = 1,
                                   weight = 2, label = prep$site$label)
  }
  states <- state_legend(prep)
  if (prep$scale_type == "binned") {
    m <- leaflet::addLegend(
      m, position = "bottomright",
      colors = c(prep$scale$colours, states$colours),
      labels = c(prep$scale$labels, states$labels),
      title = prep$legend_title, opacity = 0.85
    )
  } else {
    if (!is.null(prep$scale$limits)) {
      pal <- leaflet::colorNumeric(prep$scale$ramp, domain = prep$scale$limits)
      fmt <- prep$formatter
      m <- leaflet::addLegend(
        m, position = "bottomright", pal = pal, values = prep$scale$limits,
        title = prep$legend_title, opacity = 0.85,
        labFormat = function(type, x) legend_formatter(prep$measure)(x)
      )
    }
    if (length(states$labels)) {
      m <- leaflet::addLegend(m, position = "bottomright", colors = states$colours,
                              labels = states$labels, opacity = 0.85)
    }
  }
  esc <- htmltools::htmlEscape
  box <- paste0(
    "<div style='max-width:320px;font-size:12px;line-height:1.35'>",
    "<strong style='font-size:14px'>", esc(prep$title), "</strong>",
    paste0("<br>", esc(prep$notes), collapse = ""),
    "</div>"
  )
  foot <- paste0(
    "<div style='max-width:420px;font-size:10px;color:#425563;line-height:1.3'>",
    paste(esc(c(prep$footnotes, prep$attribution)), collapse = "<br>"),
    "</div>"
  )
  m <- leaflet::addControl(m, htmltools::HTML(box), position = "topright")
  m <- leaflet::addControl(m, htmltools::HTML(foot), position = "bottomleft")
  m
}

draw_ggplot <- function(prep) {
  a <- prep$areas[c("area_code", "area_name", "value", "numerator", "denominator",
                    "state", "fill", if (prep$scale_type == "binned") "bin")]
  states <- state_legend(prep)
  state_label <- c(zero = "Zero", suppressed = prep$suppress_text, missing = "No data")
  p <- ggplot2::ggplot()
  if (prep$scale_type == "binned") {
    a$key <- as.character(a$bin)
    is_state <- a$state != "value"
    a$key[is_state] <- state_label[as.character(a$state[is_state])]
    lv <- c(prep$scale$labels, states$labels)
    a$key <- factor(a$key, levels = lv)
    p <- p +
      ggplot2::geom_sf(data = a, ggplot2::aes(fill = .data$key), colour = "#FFFFFF", linewidth = 0.15) +
      ggplot2::scale_fill_manual(
        values = stats::setNames(c(prep$scale$colours, states$colours), lv),
        breaks = lv, drop = FALSE, name = wrap(prep$legend_title, 25)
      )
  } else {
    vals <- a[a$state == "value", ]
    rest <- a[a$state != "value", ]
    if (nrow(vals)) {
      p <- p +
        ggplot2::geom_sf(data = vals, ggplot2::aes(fill = .data$value), colour = "#FFFFFF", linewidth = 0.15) +
        ggplot2::scale_fill_gradientn(colours = prep$scale$ramp, limits = prep$scale$limits,
                                      labels = legend_formatter(prep$measure),
                                      name = wrap(prep$legend_title, 25))
    }
    if (nrow(rest)) {
      rest$key <- factor(state_label[as.character(rest$state)], levels = states$labels)
      p <- p +
        ggplot2::geom_sf(data = rest, ggplot2::aes(colour = .data$key), fill = rest$fill, linewidth = 0.15) +
        ggplot2::scale_colour_manual(
          values = stats::setNames(rep("#FFFFFF", length(states$labels)), states$labels),
          name = NULL,
          guide = ggplot2::guide_legend(override.aes = list(fill = states$colours, colour = "#9AA0A6"))
        )
    }
  }
  if (!is.null(prep$outline)) {
    p <- p + ggplot2::geom_sf(data = sf::st_sf(geometry = prep$outline), fill = NA,
                              colour = outline_colour, linewidth = 0.6, inherit.aes = FALSE)
  }
  if (!is.null(prep$site)) {
    site_sf <- sf::st_sf(geometry = sf::st_sfc(sf::st_point(c(prep$site$east, prep$site$north)), crs = 27700))
    p <- p + ggplot2::geom_sf(data = site_sf, shape = 21, size = 3, fill = "#FFB81C",
                              colour = "#212B32", stroke = 1, inherit.aes = FALSE)
  }
  p +
    ggplot2::labs(
      title = wrap(prep$title, 60),
      subtitle = if (length(prep$notes)) wrap(prep$notes, 90) else NULL,
      caption = paste(c(prep$footnotes, strwrap(prep$attribution, 110)), collapse = "\n")
    ) +
    ggplot2::theme_void() +
    ggplot2::theme(
      plot.title = ggplot2::element_text(face = "bold", size = 13),
      plot.subtitle = ggplot2::element_text(size = 10, colour = "#425563", margin = ggplot2::margin(b = 6)),
      plot.caption = ggplot2::element_text(size = 7, colour = "#425563", hjust = 0),
      plot.caption.position = "plot",
      plot.title.position = "plot",
      legend.position = "right",
      plot.margin = ggplot2::margin(8, 8, 8, 8)
    )
}

wrap <- function(x, width) {
  paste(vapply(x, function(s) paste(strwrap(s, width), collapse = "\n"), ""), collapse = "\n")
}
