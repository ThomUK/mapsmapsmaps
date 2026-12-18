nspl_url <- "https://www.arcgis.com/sharing/rest/content/items/e1091ffdb7cd4755adf3d3fe48e4ebde/data"
nspl_release <- "NSPL November 2026"
lookup_file_name <- "postcode_lookup_nspl_nov2026.rds"

# Session cache so the lookup is read from disk once per session.
lookup_cache <- new.env(parent = emptyenv())

#' Download the postcode lookup
#'
#' Downloads the ONS National Statistics Postcode Lookup (NSPL, November
#' 2026), keeps only the columns this package needs, and saves a small copy
#' on your computer. You only need to do this once per computer.
#'
#' The download is about 185 MB. It contains only postcodes and the areas
#' they belong to; **no patient data is ever sent anywhere**. Matching
#' patient postcodes happens on your computer.
#'
#' If your computer cannot reach the internet, download the NSPL zip file on
#' another computer from the ONS Open Geography Portal, copy it across, and
#' run `mmm_download_postcode_lookup(file = "path/to/NSPL_NOV_2026.zip")`.
#' Alternatively, pass the file straight to `mmm_count_postcodes(lookup = )`.
#'
#' @param file Optional path to an NSPL zip or CSV file you already have.
#'   If `NULL`, the file is downloaded from the ONS.
#' @param dir Folder to save the lookup in. The default is a folder that R
#'   uses for package caches on your computer.
#' @param overwrite Replace a lookup already saved? Default `FALSE`.
#'
#' @return The path to the saved lookup, invisibly.
#' @export
#' @examples
#' \dontrun{
#' mmm_download_postcode_lookup()
#' }
mmm_download_postcode_lookup <- function(file = NULL,
                                     dir = tools::R_user_dir("mapsmapsmaps", "cache"),
                                     overwrite = FALSE) {
  dest <- file.path(dir, lookup_file_name)
  if (file.exists(dest) && !overwrite) {
    cli::cli_inform(c(
      "v" = "The postcode lookup is already saved, so there is nothing to do.",
      "i" = "To download it again, use {.code mmm_download_postcode_lookup(overwrite = TRUE)}."
    ))
    return(invisible(dest))
  }
  if (is.null(file)) {
    file <- tempfile(fileext = ".zip")
    on.exit(unlink(file), add = TRUE)
    cli::cli_inform("Downloading the {nspl_release} from the ONS (about 185 MB). This can take a few minutes.")
    old <- options(timeout = max(3600, getOption("timeout")))
    on.exit(options(old), add = TRUE)
    utils::download.file(nspl_url, file, mode = "wb", quiet = FALSE)
  }
  cli::cli_inform("Preparing the postcode lookup. This can take a minute or two.")
  lookup <- read_nspl(file)
  dir.create(dir, showWarnings = FALSE, recursive = TRUE)
  saveRDS(lookup, dest)
  lookup_cache$default <- lookup
  cli::cli_inform(c("v" = "Saved the postcode lookup ({format(nrow(lookup), big.mark = ',')} postcodes)."))
  invisible(dest)
}

# Read an NSPL zip or CSV into the slim lookup:
#   pcd          postcode, upper case, no spaces
#   lsoa21cd     2021 LSOA code (NA if none)
#   ctry         first letter of the country code: E, W, S, N, L, M (NA if none)
#   east, north  British National Grid coordinates in metres (NA if none)
#   live         FALSE for terminated postcodes
read_nspl <- function(path) {
  if (!file.exists(path)) {
    cli::cli_abort(c(
      "Cannot find the postcode lookup file.",
      "i" = "Check the file path is correct."
    ))
  }
  if (grepl("\\.zip$", path, ignore.case = TRUE)) {
    files <- utils::unzip(path, list = TRUE)$Name
    parts <- grep("^Data/multi_csv/.*\\.csv$", files, value = TRUE)
    if (!length(parts)) parts <- grep("^Data/[^/]*\\.csv$", files, value = TRUE)
    if (!length(parts)) {
      cli::cli_abort("This zip file does not look like the ONS National Statistics Postcode Lookup.")
    }
    pieces <- lapply(parts, function(f) read_nspl_csv(function() unz(path, f)))
    out <- do.call(rbind, pieces)
  } else {
    out <- read_nspl_csv(function() file(path))
  }
  out <- out[!is.na(out$pcd) & !duplicated(out$pcd), ]
  rownames(out) <- NULL
  out
}

# `open_con` returns a fresh connection each time it is called.
read_nspl_csv <- function(open_con) {
  header <- names(utils::read.csv(open_con(), nrows = 1, check.names = FALSE))
  find_col <- function(pattern) {
    hit <- grep(pattern, header, value = TRUE)
    if (!length(hit)) {
      cli::cli_abort("This file does not look like the ONS National Statistics Postcode Lookup.")
    }
    hit[1]
  }
  cols <- c(
    pcd = find_col("^pcds$"),
    doterm = find_col("^doterm$"),
    east = find_col("^(east1m|oseast1m)$"),
    north = find_col("^(north1m|osnrth1m)$"),
    lsoa21cd = find_col("^lsoa21(cd)?$"),
    ctry = find_col("^ctry[0-9]*(cd)?$")
  )
  classes <- rep("NULL", length(header))
  classes[match(cols, header)] <- "character"
  x <- utils::read.csv(open_con(), colClasses = classes, check.names = FALSE,
                       na.strings = c("", "NA"))
  x <- x[cols]
  names(x) <- names(cols)
  data.frame(
    pcd = mmm_normalise_postcode(x$pcd),
    lsoa21cd = x$lsoa21cd,
    ctry = substr(x$ctry, 1, 1),
    east = suppressWarnings(as.integer(x$east)),
    north = suppressWarnings(as.integer(x$north)),
    live = is.na(x$doterm),
    stringsAsFactors = FALSE
  )
}

# Find and load the lookup: a path given by the user, or the saved copy.
get_lookup <- function(lookup = NULL, call = rlang::caller_env()) {
  if (is.data.frame(lookup)) {
    return(check_lookup_table(lookup, call))
  }
  if (!is.null(lookup)) {
    if (!is.character(lookup) || length(lookup) != 1) {
      cli::cli_abort("{.arg lookup} must be the path to a file, in quotes.", call = call)
    }
    key <- normalizePath(lookup, mustWork = FALSE)
    if (!is.null(lookup_cache[[key]])) return(lookup_cache[[key]])
    if (!file.exists(lookup)) {
      cli::cli_abort(c(
        "Cannot find the postcode lookup file you gave in {.arg lookup}.",
        "i" = "Check the file path is correct. On Windows, use / rather than \\ in paths."
      ), call = call)
    }
    res <- if (grepl("\\.rds$", lookup, ignore.case = TRUE)) {
      check_lookup_table(readRDS(lookup), call)
    } else {
      read_nspl(lookup)
    }
    lookup_cache[[key]] <- res
    return(res)
  }
  if (!is.null(lookup_cache$default)) return(lookup_cache$default)
  path <- file.path(tools::R_user_dir("mapsmapsmaps", "cache"), lookup_file_name)
  if (!file.exists(path)) {
    cli::cli_abort(c(
      "The postcode lookup has not been downloaded yet.",
      "i" = "Run {.code mmm_download_postcode_lookup()} once to download it (about 185 MB).",
      "i" = "No internet on this computer? See {.code ?mmm_download_postcode_lookup} for how to use a copied file."
    ), call = call)
  }
  lookup_cache$default <- check_lookup_table(readRDS(path), call)
  lookup_cache$default
}

check_lookup_table <- function(x, call) {
  need <- c("pcd", "lsoa21cd", "ctry", "east", "north", "live")
  if (!is.data.frame(x) || !all(need %in% names(x))) {
    cli::cli_abort(c(
      "This file is not a postcode lookup made by {.fn mmm_download_postcode_lookup}.",
      "i" = "Pass the NSPL zip or CSV file itself instead, or run {.code mmm_download_postcode_lookup()}."
    ), call = call)
  }
  x
}

#' Normalise postcodes
#'
#' Converts postcodes to upper case and removes all spaces, so that
#' `"ng1 1aa"`, `"NG11AA"` and `"NG1  1AA"` all match.
#'
#' @param x A character vector of postcodes.
#' @return A character vector the same length as `x`.
#' @export
#' @examples
#' mmm_normalise_postcode(c("ng1 1aa", " NG1  1AA ", NA))
mmm_normalise_postcode <- function(x) {
  x <- toupper(as.character(x))
  gsub("[^A-Z0-9]", "", x)
}

# Postcode shape: outward code (2-4 characters) then inward code (digit and
# two letters).
postcode_pattern <- "^[A-Z]{1,2}[0-9][A-Z0-9]?[0-9][A-Z]{2}$"
