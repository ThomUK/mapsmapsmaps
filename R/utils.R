`%||%` <- function(x, y) if (is.null(x)) y else x

# Resolve a column argument given bare (postcode) or in quotes ("postcode").
# Returns the column name, or NULL if the argument was NULL.
column_name <- function(quo, data, arg, call = rlang::caller_env()) {
  if (rlang::quo_is_null(quo) || rlang::quo_is_missing(quo)) return(NULL)
  expr <- rlang::quo_get_expr(quo)
  name <- if (is.character(expr) && length(expr) == 1) {
    expr
  } else if (rlang::is_symbol(expr)) {
    rlang::as_string(expr)
  } else {
    cli::cli_abort(c(
      "{.arg {arg}} must be the name of one column in your data.",
      "i" = "For example: {.code {arg} = my_column}"
    ), call = call)
  }
  if (!name %in% names(data)) {
    cli::cli_abort(c(
      "Your data has no column called {.val {name}} (given in {.arg {arg}}).",
      "i" = "Your columns are: {.val {names(data)}}.",
      "i" = "Column names must match exactly, including capital letters."
    ), call = call)
  }
  name
}

check_data_frame <- function(data, call = rlang::caller_env()) {
  if (!is.data.frame(data)) {
    cli::cli_abort(c(
      "The first argument must be a data frame (a table of data).",
      "i" = "You gave an object of class {.cls {class(data)}}."
    ), call = call)
  }
  if (inherits(data, "sf")) data <- sf::st_drop_geometry(data)
  data
}

# The bundled area tables. Geometry stored in British National Grid.
geo_table <- function(level) {
  switch(level, lsoa = geo_lsoa, msoa = geo_msoa)
}
geo_code_col <- function(level) paste0(level, "21cd")
geo_name_col <- function(level) paste0(level, "_name")

level_label <- function(level, plural = TRUE) {
  paste0(toupper(level), if (plural) "s")
}

fmt_n <- function(x) format(x, big.mark = ",", scientific = FALSE, trim = TRUE)

# Round to the nearest multiple of `to`; NULL means no rounding.
round_to_nearest <- function(x, to) {
  if (is.null(to)) return(x)
  round(x / to) * to
}

# TRUE where a count is too small to show. Zeros are small unless
# suppress_zeros is FALSE.
is_small <- function(x, threshold, zeros) {
  if (is.null(threshold)) {
    return(if (zeros) !is.na(x) & x == 0 else rep(FALSE, length(x)))
  }
  !is.na(x) & x < threshold & (x > 0 | zeros)
}
