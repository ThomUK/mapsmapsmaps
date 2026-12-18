test_that("the README quick start runs as written", {
  readme <- testthat::test_path("..", "..", "README.md")
  skip_if_not(file.exists(readme), "README not available in installed package")
  lines <- readLines(readme, encoding = "UTF-8")
  start <- which(lines == "## Quick start")
  fences <- which(startsWith(lines, "```"))
  open <- fences[fences > start][1]
  close <- fences[fences > open][1]
  code <- lines[(open + 1):(close - 1)]
  code <- code[!startsWith(code, "#>") & code != "library(mapsmapsmaps)"]
  env <- new.env(parent = asNamespace("mapsmapsmaps"))
  expect_no_error(suppressMessages(eval(parse(text = code), envir = env)))
  expect_s3_class(env$patients, "mm_counts")
  expect_s3_class(env$dna, "mm_counts")
})

test_that("example data is made up and shaped as documented", {
  expect_named(example_appointments,
               c("appointment_id", "patient_id", "postcode", "appointment_date", "dna"))
  expect_equal(length(unique(example_appointments$patient_id)), 6000)
  expect_type(example_appointments$dna, "logical")
  x <- mmm_count_postcodes(example_appointments, postcode, flag = dna,
                       lookup = example_lookup, quiet = TRUE)
  expect_gt(sum(!x$suppressed), 50)
})
