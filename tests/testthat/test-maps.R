# Distinctive exact counts. After suppression (below 7) and rounding (to 5),
# none of the exact values below should appear anywhere in a map.
msoa_counts <- function(within = "QT1") {
  g <- sf::st_drop_geometry(mmm_icb_boundaries(within))
  n <- nrow(g)
  exact <- rep(c(1237L, 3L, 6L, 0L, 48L, 7L, 913L, 12L), length.out = n)
  data.frame(code = g$msoa21cd, n = exact)
}

widget_json <- function(m) as.character(jsonlite::toJSON(m$x, auto_unbox = TRUE, force = TRUE))

# All text a reader can see: hover labels, legend and text boxes.
widget_text <- function(m) {
  txt <- unlist(lapply(m$x$calls, function(cl) {
    # Drop shapes (the first argument of polygon and line layers).
    if (cl$method %in% c("addPolygons", "addPolylines")) unlist(cl$args[-1]) else unlist(cl$args)
  }))
  paste(as.character(txt[!vapply(txt, is.numeric, logical(1))]), collapse = "\n")
}

plot_numbers <- function(p) {
  layers <- lapply(p$layers, function(l) if (is.data.frame(l$data)) sf::st_drop_geometry(l$data) else NULL)
  vals <- unlist(lapply(Filter(Negate(is.null), layers), function(d) {
    unlist(d[vapply(d, is.numeric, logical(1))])
  }))
  vals[!is.na(vals)]
}

test_that("type is required and never guessed", {
  d <- msoa_counts()
  expect_error(mmm_icb_map(d, n, within = "QT1"), "type")
  expect_error(mmm_icb_plot(d, n, within = "QT1"), "type")
})

test_that("value types are checked", {
  d <- msoa_counts()
  d$p <- 1.5
  expect_error(mmm_icb_plot(d, p, "proportion", within = "QT1"), "between 0 and 1")
  d$p <- 0.5
  d$den <- 1000L
  expect_warning(mmm_icb_plot(d, p, "percent", within = "QT1", denominator = den), "proportions")
  d$p <- 150
  expect_error(mmm_icb_plot(d, p, "percent", within = "QT1"), "between 0 and 100")
  d$n2 <- d$n + 0.5
  expect_error(mmm_icb_plot(d, n2, "count", within = "QT1"), "whole numbers")
})

test_that("duplicate area codes are an error and unmatched codes are listed", {
  d <- msoa_counts()
  expect_error(mmm_icb_plot(rbind(d, d[1, ]), n, "count", within = "QT1"), d$code[1])
  d2 <- rbind(d, data.frame(code = "E02999999", n = 50))
  expect_warning(mmm_icb_plot(d2, n, "count", within = "QT1"), "E02999999")
})

test_that("leaflet widget holds no suppressed or unrounded values", {
  d <- msoa_counts()
  m <- mmm_icb_map(d, n, "count", within = "QT1")
  txt <- widget_text(m)
  labels <- strsplit(txt, "\n")[[1]]
  labels <- labels[grepl("^<strong>", labels)]
  last <- sub(".*<br>", "", labels)
  shown <- as.numeric(gsub(",", "", last[grepl("^[0-9,]+$", last)]))
  expect_true(length(shown) > 0)
  expect_true(all(shown %% 5 == 0))
  for (v in c("1,237", "1237", "913 ", "48 ", ">12 ", ">6 ", ">3 ")) {
    expect_false(grepl(v, txt, fixed = TRUE), info = v)
  }
  expect_true(grepl("1,235", txt, fixed = TRUE))
  expect_true(grepl("Suppressed (fewer than 7)", txt, fixed = TRUE))
  # The widget holds only colours, labels and shapes: no data columns.
  poly <- Filter(function(cl) cl$method == "addPolygons", m$x$calls)[[1]]
  expect_false(any(c("value", "numerator", "denominator", "n") %in% names(poly$args)))
})

test_that("ggplot holds no suppressed or unrounded values", {
  d <- msoa_counts()
  p <- mmm_icb_plot(d, n, "count", within = "QT1")
  vals <- plot_numbers(p)
  expect_true(length(vals) > 0)
  expect_true(all(vals %% 5 == 0))
  expect_false(any(vals %in% c(1237, 913, 48, 12, 6, 3)))
  # The data carried in the plot has NA for every suppressed area.
  dat <- p$layers[[1]]$data
  expect_true(all(is.na(dat$value[dat$state == "suppressed"])))
})

test_that("rates are calculated from exact counts, then counts rounded", {
  d <- msoa_counts()
  d$den <- 1000L
  d$n[d$n == 0] <- 100L
  p <- mmm_icb_plot(d, n, "count", within = "QT1", denominator = den, per = 1000)
  dat <- p$layers[[1]]$data
  # 913 / 1000 * 1000 = 913.0 exactly (not 915 from the rounded count).
  expect_true(913 %in% dat$value)
  expect_true(all(dat$numerator %% 5 == 0, na.rm = TRUE) || all(is.na(dat$numerator)))
})

test_that("percentages without counts warn; a denominator enables suppression", {
  d <- msoa_counts()
  d$pct <- 10
  expect_warning(mmm_icb_plot(d, pct, "percent", within = "QT1"), "cannot be suppressed")
  d$den <- rep(c(30L, 1000L), length.out = nrow(d))
  p <- mmm_icb_plot(d, pct, "percent", within = "QT1", denominator = den)
  dat <- p$layers[[1]]$data
  # 10% of 30 is 3: suppressed.
  expect_true(all(dat$state[dat$area_code %in% d$code[d$den == 30]] == "suppressed"))
})

test_that("missing, suppressed and zero are distinct", {
  d <- msoa_counts()[1:20, ]
  d$n[1] <- 0L
  p <- mmm_icb_plot(d, n, "count", within = "QT1", suppress_zeros = FALSE)
  dat <- p$layers[[1]]$data
  expect_setequal(intersect(c("zero", "suppressed", "missing"), as.character(dat$state)),
                  c("zero", "suppressed", "missing"))
  key <- as.character(dat$key)
  expect_true(all(c("Zero", "Suppressed (fewer than 7)", "No data") %in% key))
  m <- mmm_icb_map(d, n, "count", within = "QT1", suppress_zeros = FALSE)
  json <- widget_json(m)
  expect_true(all(vapply(c("Zero", "No data", "Suppressed"), grepl, logical(1), x = json, fixed = TRUE)))
})

test_that("areas absent from mmm_count_postcodes() output are zero, suppressed by default", {
  lk <- fake_lookup()
  d <- data.frame(postcode = rep(lk$pcd[1], 20))
  x <- mmm_count_postcodes(d, postcode, lookup = lk, quiet = TRUE)
  p <- mmm_icb_plot(x, n, "count", within = "QT1")
  dat <- p$layers[[1]]$data
  expect_equal(sum(dat$state == "value"), 1)
  expect_true(all(dat$state[dat$state != "value"] == "suppressed"))
  p2 <- mmm_icb_plot(x, n, "count", within = "QT1", suppress_zeros = FALSE)
  expect_true(all(p2$layers[[1]]$data$state %in% c("value", "zero")))
})

test_that("works for an ICB and a sub-ICB at LSOA and MSOA level", {
  for (within in c("QT1", "00T")) {
    for (level in c("msoa", "lsoa")) {
      g <- sf::st_drop_geometry(mmm_icb_boundaries(within, level))
      d <- data.frame(code = g[[1]], n = 50L)
      m <- mmm_icb_map(d, n, "count", within = within)
      p <- mmm_icb_plot(d, n, "count", within = within)
      expect_s3_class(m, "leaflet")
      expect_s3_class(p, "ggplot")
      expect_equal(nrow(p$layers[[1]]$data), nrow(g))
    }
  }
})

test_that("within accepts ODS and ONS codes, case-insensitively", {
  d <- msoa_counts()
  a <- mmm_icb_plot(d, n, "count", within = "qt1")
  b <- mmm_icb_plot(d, n, "count", within = "E54000060")
  expect_equal(nrow(a$layers[[1]]$data), nrow(b$layers[[1]]$data))
  expect_error(mmm_icb_plot(d, n, "count", within = "NOPE"), "mmm_icb_codes")
})

test_that("areas outside within are counted, rounded, in the subtitle", {
  d <- msoa_counts()
  g <- sf::st_drop_geometry(mmm_icb_boundaries("00T"))
  d <- rbind(d, data.frame(code = g$msoa21cd[1:2], n = c(101L, 1001L)))
  p <- mmm_icb_plot(d, n, "count", within = "QT1")
  expect_match(p$labels$subtitle, "1,100 counted outside")
  small <- rbind(msoa_counts(), data.frame(code = g$msoa21cd[1], n = 4L))
  p2 <- mmm_icb_plot(small, n, "count", within = "QT1")
  expect_match(p2$labels$subtitle, "^Some counted|Fewer than 7", ignore.case = TRUE)
  expect_false(grepl("\\b4\\b", p2$labels$subtitle))
})

test_that("distance filter keeps areas near the site and reports the rest", {
  d <- msoa_counts()
  d$n <- 50L
  site <- c(-1.1500, 52.9540)
  p_all <- mmm_icb_plot(d, n, "count", within = "QT1")
  p <- mmm_icb_plot(d, n, "count", within = "QT1", site = site, distance = 10)
  n_near <- nrow(p$layers[[1]]$data)
  expect_lt(n_near, nrow(p_all$layers[[1]]$data))
  expect_gt(n_near, 0)
  expect_match(p$labels$subtitle, "more\\s+than 10 km from the site")
  pm <- mmm_icb_plot(d, n, "count", within = "QT1", site = site, distance = 10, units = "mi")
  expect_gt(nrow(pm$layers[[1]]$data), n_near)
  named <- mmm_icb_plot(d, n, "count", within = "QT1", site = c("City Hospital" = "TQ1 0AA"),
                    distance = 10, lookup = fake_lookup())
  expect_match(named$labels$subtitle, "City Hospital")
  expect_error(mmm_icb_plot(d, n, "count", distance = 10), "site")
})

test_that("without within, only areas in the data are drawn", {
  d <- msoa_counts()[1:5, ]
  d$n <- 50L
  p <- mmm_icb_plot(d, n, "count")
  expect_equal(nrow(p$layers[[1]]$data), 5)
})

test_that("population denominators and both scale types work", {
  d <- msoa_counts()
  d$n <- 100L
  for (sc in c("binned", "continuous")) {
    m <- mmm_icb_map(d, n, "count", within = "QT1", denominator = pop_65_plus, per = 1000, scale = sc)
    p <- mmm_icb_plot(d, n, "count", within = "QT1", denominator = population, per = 1000, scale = sc)
    expect_s3_class(m, "leaflet")
    expect_s3_class(p, "ggplot")
  }
  p <- mmm_icb_plot(d, n, "count", within = "QT1", breaks = c(0, 5, 10, 20))
  expect_s3_class(p, "ggplot")
  p <- mmm_icb_plot(d, n, "count", within = "QT1", breaks = "quantile")
  expect_s3_class(p, "ggplot")
})

test_that("map and plot agree on every area", {
  d <- msoa_counts()
  m <- mmm_icb_map(d, n, "count", within = "QT1")
  p <- mmm_icb_plot(d, n, "count", within = "QT1")
  json <- widget_json(m)
  dat <- p$layers[[1]]$data
  for (lab in unique(dat$area_name)) {
    expect_true(grepl(htmltools::htmlEscape(lab), json, fixed = TRUE), info = lab)
  }
})

test_that("boundary vintage is always reported", {
  p <- mmm_icb_plot(msoa_counts(), n, "count", within = "QT1")
  expect_match(p$labels$caption, "April 2026")
  m <- mmm_icb_map(msoa_counts(), n, "count", within = "QT1")
  expect_true(grepl("April 2026", widget_json(m), fixed = TRUE))
  expect_error(mmm_icb_plot(msoa_counts(), n, "count", boundaries = "2024-04"), "April 2026")
})

test_that("alternative names are used", {
  d <- msoa_counts()
  p <- mmm_icb_plot(d, n, "count", within = "QT1", names = stats::setNames("My Place", d$code[1]))
  expect_true("My Place" %in% p$layers[[1]]$data$area_name)
})

test_that("mmm_check_areas reports matched, unmatched and duplicated", {
  d <- data.frame(code = c("E02002890", "E02002890", "E02999999"))
  expect_message(res <- mmm_check_areas(d, code), "do not match")
  expect_equal(res$duplicated, "E02002890")
  expect_equal(res$unmatched, "E02999999")
})

test_that("mmm_icb_codes and mmm_icb_boundaries", {
  expect_true("QT1" %in% mmm_icb_codes("Nottingham")$ods_code)
  b <- mmm_icb_boundaries("QT1", "lsoa")
  expect_s3_class(b, "sf")
  expect_equal(sf::st_crs(b)$epsg, 27700L)
})
