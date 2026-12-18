# Disclosure control defaults. These are the only place the default numbers
# are written down. Local information governance should decide the values.
mm_defaults <- list(
  suppress_below = 7,
  round_to = 5,
  suppress_zeros = TRUE
)

mm_option <- function(name) {
  getOption(paste0("mapsmapsmaps.", name), mm_defaults[[name]])
}

#' Disclosure control settings
#'
#' These functions give the settings that `mmm_count_postcodes()`, `mmm_icb_map()`
#' and `mmm_icb_plot()` use when you do not say otherwise. The package defaults
#' are to suppress counts below 7, suppress zeros, and round counts to the
#' nearest 5. Your local information governance team should confirm these.
#'
#' Change them for the rest of your R session with [options()]:
#'
#' ```r
#' options(
#'   mapsmapsmaps.suppress_below = 10,
#'   mapsmapsmaps.round_to = 5,
#'   mapsmapsmaps.suppress_zeros = TRUE
#' )
#' ```
#'
#' Or change them for one map by passing `suppress_below`, `round_to` or
#' `suppress_zeros` to the function. Arguments win over options.
#'
#' To turn suppression or rounding off you must say so explicitly, with
#' `suppress_below = NULL` or `round_to = NULL`.
#'
#' @section What suppression does not protect against:
#' Suppression hides small numbers in each area, but a hidden value can
#' sometimes be worked out by subtraction. For example, if you also publish
#' the total for the whole ICB, someone can subtract every visible area from
#' it. This package does not hide extra areas to prevent that ("secondary
#' suppression"). Rounding makes subtraction less exact, but think about
#' what else you are publishing alongside the map.
#'
#' @return `mmm_default_suppress_below()` and `mmm_default_round_to()` return a
#'   number, or `NULL` if turned off. `mmm_default_suppress_zeros()` returns
#'   `TRUE` or `FALSE`.
#' @name disclosure
#' @examples
#' mmm_default_suppress_below()
#' mmm_default_round_to()
#' mmm_default_suppress_zeros()
NULL

#' @rdname disclosure
#' @export
mmm_default_suppress_below <- function() mm_option("suppress_below")

#' @rdname disclosure
#' @export
mmm_default_round_to <- function() mm_option("round_to")

#' @rdname disclosure
#' @export
mmm_default_suppress_zeros <- function() isTRUE(mm_option("suppress_zeros"))

check_threshold <- function(x, arg, call = rlang::caller_env()) {
  if (is.null(x)) return(invisible(NULL))
  if (!is.numeric(x) || length(x) != 1 || is.na(x) || x < 1) {
    cli::cli_abort(
      c("{.arg {arg}} must be a single whole number of 1 or more, or {.code NULL} to turn it off.",
        "i" = "For example: {.code {arg} = 7}"),
      call = call
    )
  }
  invisible(NULL)
}
