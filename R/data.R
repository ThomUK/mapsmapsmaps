#' Example appointments (made up)
#'
#' A made-up table of outpatient appointments, laid out the way
#' [mmm_count_postcodes()] expects: **one row per record**, here one row per
#' booked appointment. Use it to try the package without real patient data.
#'
#' Everything about the "patients" is invented: ids, dates and attendance.
#' The postcodes are real postcodes, mostly in Nottingham and
#' Nottinghamshire, picked at random. A few rows have the problems real data
#' has: mixed case, missing spaces, missing or invalid postcodes, no fixed
#' abode (`ZZ99`) codes, patients living in neighbouring ICBs, and three in
#' Wales or Scotland. Missed appointments are made more likely near
#' Nottingham city centre so the maps have a pattern to show.
#'
#' Your own data can have any column names and any other columns. Only the
#' columns you name in [mmm_count_postcodes()] are used.
#'
#' @format A tibble with 18,829 rows (6,000 patients) and 5 columns:
#' \describe{
#'   \item{appointment_id}{Made-up appointment reference.}
#'   \item{patient_id}{Made-up patient identifier. In real data this might be
#'     an NHS number or a pseudonymised id. Give it to `id` to count each
#'     patient once.}
#'   \item{postcode}{The patient's home postcode, as text. Case and spacing
#'     do not matter.}
#'   \item{appointment_date}{Made-up appointment date (a `Date`).}
#'   \item{dna}{`TRUE` if the patient did not attend, otherwise `FALSE`.
#'     Give it to `flag` to get the DNA rate per booked appointment.}
#' }
#' @seealso [example_lookup] to count these postcodes without downloading the
#'   full postcode lookup.
#' @examples
#' head(example_appointments)
#' mmm_count_postcodes(example_appointments, postcode, lookup = example_lookup)
"example_appointments"

#' Example postcode lookup
#'
#' A small postcode lookup holding only the postcodes in
#' [example_appointments], plus Nottingham City Hospital (NG5 1PB) to use as
#' a `site`. It lets the examples run without downloading the full lookup.
#'
#' Pass it to `lookup` in [mmm_count_postcodes()], [mmm_icb_map()] or [mmm_icb_plot()].
#' For your own data, use [mmm_download_postcode_lookup()] instead: this lookup
#' will not find most postcodes.
#'
#' @format A data frame with one row per postcode:
#' \describe{
#'   \item{pcd}{Postcode in upper case with no spaces.}
#'   \item{lsoa21cd}{The 2021 LSOA the postcode is in.}
#'   \item{ctry}{Country: `E` England, `W` Wales, `S` Scotland,
#'     `N` Northern Ireland.}
#'   \item{east, north}{Postcode position, British National Grid, metres.}
#'   \item{live}{`FALSE` if the postcode has been terminated.}
#' }
#' @source ONS National Statistics Postcode Lookup, November 2026. Contains
#'   OS data © Crown copyright and database right 2026. Contains Royal Mail
#'   data © Royal Mail copyright and database right 2026. Source: Office for
#'   National Statistics licensed under the Open Government Licence v3.0.
"example_lookup"
