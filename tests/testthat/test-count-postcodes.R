test_that("postcodes are normalised", {
  expect_equal(mmm_normalise_postcode(c("ng1 1aa", " NG1  1AA ", "NG11AA", NA)),
               c("NG11AA", "NG11AA", "NG11AA", NA))
})

test_that("records are counted per area, with every row counting", {
  lk <- fake_lookup()
  g <- notts_lsoas()
  d <- data.frame(postcode = pretty_pc(rep(lk$pcd[1:3], times = c(8, 9, 10))))
  x <- mmm_count_postcodes(d, postcode, level = "lsoa", lookup = lk, quiet = TRUE)
  expect_equal(x$area_code, sort(lk$lsoa21cd[1:3]))
  expect_equal(sum(x$n), 27)
  expect_equal(attr(x, "unit"), "records")
  expect_true(all(!x$suppressed))
  expect_s3_class(x, "mm_counts")
})

test_that("with id, each patient counts once per area", {
  lk <- fake_lookup()
  d <- data.frame(postcode = rep(lk$pcd[1], 20), id = rep(1:10, 2))
  x <- mmm_count_postcodes(d, postcode, level = "lsoa", id = id, lookup = lk, quiet = TRUE)
  expect_equal(x$n, 10)
  expect_equal(attr(x, "unit"), "patients")
})

test_that("MSOA level aggregates LSOAs to their parent MSOA", {
  lk <- fake_lookup()
  g <- notts_lsoas()
  msoa <- g$msoa21cd[1]
  pcs <- lk$pcd[lk$lsoa21cd %in% g$lsoa21cd[g$msoa21cd == msoa]]
  d <- data.frame(postcode = rep(pcs, each = 5))
  x <- mmm_count_postcodes(d, postcode, lookup = lk, quiet = TRUE)
  expect_equal(x$area_code, msoa)
  expect_equal(x$n, 5 * length(pcs))
})

test_that("small counts are suppressed by default and opting out is explicit", {
  lk <- fake_lookup()
  d <- data.frame(postcode = rep(lk$pcd[1:2], times = c(3, 12)))
  x <- mmm_count_postcodes(d, postcode, level = "lsoa", lookup = lk, quiet = TRUE)
  expect_equal(x$suppressed, c(TRUE, FALSE)[order(lk$lsoa21cd[1:2])])
  expect_true(is.na(x$n[x$suppressed]))
  y <- mmm_count_postcodes(d, postcode, level = "lsoa", lookup = lk, quiet = TRUE,
                       suppress_below = NULL)
  expect_false(any(y$suppressed))
  expect_setequal(y$n, c(3, 12))
})

test_that("options change the default threshold", {
  lk <- fake_lookup()
  d <- data.frame(postcode = rep(lk$pcd[1], 8))
  withr::with_options(list(mapsmapsmaps.suppress_below = 10), {
    x <- mmm_count_postcodes(d, postcode, level = "lsoa", lookup = lk, quiet = TRUE)
  })
  expect_true(x$suppressed)
})

test_that("flag gives numerator, denominator and proportion, suppressing on all three", {
  lk <- fake_lookup()
  d <- data.frame(
    postcode = rep(lk$pcd[1:3], each = 40),
    # Area 1: 10 of 40; area 2: 2 of 40 (numerator small); area 3: 37 of 40 (difference small)
    dna = c(rep(c(TRUE, FALSE), c(10, 30)), rep(c(TRUE, FALSE), c(2, 38)), rep(c(TRUE, FALSE), c(37, 3)))
  )
  x <- mmm_count_postcodes(d, postcode, level = "lsoa", flag = dna, lookup = lk, quiet = TRUE)
  x <- x[match(lk$lsoa21cd[1:3], x$area_code), ]
  expect_equal(x$numerator[1], 10)
  expect_equal(x$denominator[1], 40)
  expect_equal(x$proportion[1], 0.25)
  expect_equal(x$suppressed, c(FALSE, TRUE, TRUE))
  expect_true(all(is.na(x$proportion[2:3])))
})

test_that("flag with id counts patients with any flagged row", {
  lk <- fake_lookup()
  d <- data.frame(postcode = lk$pcd[1], id = rep(1:20, each = 2),
                  dna = rep(c(TRUE, FALSE), 20) & rep(1:20, each = 2) <= 8)
  x <- mmm_count_postcodes(d, postcode, level = "lsoa", id = id, flag = dna,
                       lookup = lk, quiet = TRUE)
  expect_equal(x$numerator, 8)
  expect_equal(x$denominator, 20)
})

test_that("problem rows are classified and reported as numbers only", {
  lk <- fake_lookup()
  d <- data.frame(postcode = c(rep(lk$pcd[1], 10), "", NA, "ZZ99 3VZ", "not a postcode",
                               "XX1 1XX", "CF99 1ZZ", pretty_pc(lk$pcd[2])))
  msg <- conditions_text(mmm_count_postcodes(d, postcode, level = "lsoa", lookup = lk))
  expect_match(msg, "11 of 17 rows matched")
  expect_match(msg, "1 row using terminated|\\(1 using terminated")
  expect_match(msg, "2 rows: missing postcode")
  expect_match(msg, "1 row: not a valid postcode")
  expect_match(msg, "1 row: postcode not found")
  expect_match(msg, "1 row: no fixed abode")
  expect_match(msg, "1 row: outside England")
})

test_that("no message, warning or error ever contains a postcode or patient id", {
  lk <- fake_lookup()
  pcs <- c(pretty_pc(lk$pcd[1:5]), "ZZ99 3VZ", "BAD P0STC0DE", "XX1 1XX", "CF99 1ZZ")
  ids <- c(paste0("PATIENT-", 90001:90005), "PATIENT-90006", "PATIENT-90007",
           "PATIENT-90008", "PATIENT-90009")
  d <- data.frame(postcode = pcs, id = ids, dna = c(TRUE, NA, FALSE, TRUE, FALSE, TRUE, FALSE, TRUE, FALSE))
  d2 <- d
  d2$dna <- as.character(d2$dna)
  texts <- c(
    conditions_text(mmm_count_postcodes(d, postcode, level = "lsoa", lookup = lk)),
    conditions_text(mmm_count_postcodes(d, postcode, level = "msoa", id = id, flag = dna, lookup = lk)),
    conditions_text(mmm_count_postcodes(d, postcode, id = id, lookup = lk, suppress_below = NULL)),
    conditions_text(mmm_count_postcodes(d2, postcode, flag = dna, lookup = lk)),
    conditions_text(mmm_count_postcodes(d, wrong_column, lookup = lk)),
    conditions_text(mmm_count_postcodes(d, postcode, lookup = "no/such/file.rds")),
    conditions_text(mmm_count_postcodes(d$postcode, lookup = lk))
  )
  all_text <- paste(texts, collapse = "\n")
  expect_true(nchar(all_text) > 0)
  forms <- unique(c(pcs, toupper(pcs), mmm_normalise_postcode(pcs), lk$pcd[1:5]))
  for (p in forms) expect_false(grepl(p, all_text, fixed = TRUE), info = p)
  for (i in ids) expect_false(grepl(i, all_text, fixed = TRUE), info = i)
})

test_that("a missing lookup gives instructions, not a crash", {
  withr::local_envvar(R_USER_CACHE_DIR = withr::local_tempdir())
  rm(list = ls(lookup_cache), envir = lookup_cache)
  d <- data.frame(postcode = "TQ1 0AA")
  expect_error(mmm_count_postcodes(d, postcode), "mmm_download_postcode_lookup")
})

test_that("an NSPL-style CSV can be used as a local lookup", {
  lk <- fake_lookup()
  f <- withr::local_tempfile(fileext = ".csv")
  utils::write.csv(data.frame(
    pcd7 = lk$pcd, pcds = pretty_pc(lk$pcd), dointr = "202001",
    doterm = ifelse(lk$live, "", "202301"), east1m = lk$east, north1m = lk$north,
    lsoa21cd = lk$lsoa21cd, ctry26cd = ifelse(lk$ctry == "E", "E92000001", "W92000004")
  ), f, row.names = FALSE)
  d <- data.frame(postcode = rep(pretty_pc(lk$pcd[1]), 9))
  x <- mmm_count_postcodes(d, postcode, level = "lsoa", lookup = f, quiet = TRUE)
  expect_equal(x$n, 9)
})
