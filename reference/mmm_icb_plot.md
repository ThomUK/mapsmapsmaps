# Static map of an ICB or sub-ICB

Draws the same map as
[`mmm_icb_map()`](https://thomuk.github.io/mapsmapsmaps/reference/mmm_icb_map.md),
as a ggplot2 chart for Word, PowerPoint and PDF. It takes the same
arguments, and the two always agree because they share one preparation
step. Save it with
[`ggplot2::ggsave()`](https://ggplot2.tidyverse.org/reference/ggsave.html),
for example `ggsave("map.png", width = 8, height = 8)`.

## Usage

``` r
mmm_icb_plot(
  data,
  value,
  type,
  within = NULL,
  site = NULL,
  distance = Inf,
  units = c("km", "mi"),
  area = NULL,
  level = NULL,
  denominator = NULL,
  per = NULL,
  boundaries = "2026-04",
  scale = c("binned", "continuous"),
  breaks = "pretty",
  names = NULL,
  title = NULL,
  suppress_below = mmm_default_suppress_below(),
  round_to = mmm_default_round_to(),
  suppress_zeros = mmm_default_suppress_zeros(),
  lookup = NULL
)
```

## Arguments

- data:

  A data frame with one row per area: either the output of
  [`mmm_count_postcodes()`](https://thomuk.github.io/mapsmapsmaps/reference/mmm_count_postcodes.md),
  or your own table with a column of 2021 LSOA codes (starting `E01`) or
  MSOA codes (starting `E02`) and a column of values, for example:

      msoa_code  dna  booked
      E02002868   35     425
      E02002869   41     398

  Each area may appear only once. Areas missing from the table are shown
  as "no data".

- value:

  The column to map, such as `n`.

- type:

  What kind of numbers `value` holds. Required, because the package will
  not guess:

  - `"count"`: whole numbers, such as numbers of patients. Raw counts
    mostly show where people live, so consider a `denominator`.

  - `"proportion"`: between 0 and 1. Shown as a percentage.

  - `"percent"`: between 0 and 100.

- within:

  Optional ICB or sub-ICB to map, as an ODS code (such as `"QT1"`) or
  ONS code (such as `"E54000060"`). Every area inside it is drawn, and
  the number left outside is noted on the map. Use
  [`mmm_icb_codes()`](https://thomuk.github.io/mapsmapsmaps/reference/mmm_icb_codes.md)
  to find codes. If `NULL`, every area in your data is drawn.

- site:

  Optional place to measure `distance` from: a postcode such as
  `"NG5 1PB"`, or longitude and latitude such as `c(-1.16, 52.99)`. Name
  it to label the map, such as `c("City Hospital" = "NG5 1PB")` or
  `c("City Hospital" = -1.16, 52.99)`. A postcode needs the postcode
  lookup; see
  [`mmm_download_postcode_lookup()`](https://thomuk.github.io/mapsmapsmaps/reference/mmm_download_postcode_lookup.md).

- distance:

  Only draw areas whose centre is within this straight-line distance of
  `site`. The default, `Inf`, draws all. Combines with `within`: an area
  must meet both.

- units:

  Units for `distance`: `"km"` (default) or `"mi"` (miles).

- area:

  The column holding area codes. Usually found automatically.

- level:

  `"lsoa"` or `"msoa"`. Usually worked out from the codes.

- denominator:

  Optional denominator to turn counts into a percentage or rate. Either
  a column in your data, or the resident population (mid-2025):
  `population`, `pop_0_15`, `pop_16_64` or `pop_65_plus`.

- per:

  With a `denominator`, show a rate per this many, such as `per = 1000`.
  Without `per`, a percentage is shown.

- boundaries:

  Boundary vintage. Only `"2026-04"` (ICBs and sub-ICBs as at
  April 2026) is available.

- scale:

  `"binned"` (default) for a few colour bands, or `"continuous"` for a
  smooth colour range.

- breaks:

  For binned maps: `"pretty"` (default) for round numbers, `"quantile"`
  for bands holding similar numbers of areas, or your own numbers, such
  as `c(0, 10, 20, 50)`.

- names:

  Optional alternative area names: a data frame with area code then
  name, or a named vector such as `c(E02002890 = "City Centre")`.

- title:

  Optional title. If `NULL`, one is written for you.

- suppress_below, round_to, suppress_zeros:

  Disclosure control. See
  [disclosure](https://thomuk.github.io/mapsmapsmaps/reference/disclosure.md)
  for the defaults and how to change them.

- lookup:

  Postcode lookup for a `site` postcode. See
  [`mmm_count_postcodes()`](https://thomuk.github.io/mapsmapsmaps/reference/mmm_count_postcodes.md).

## Value

A ggplot2 object.

## Details

Areas left out (outside `within`, beyond `distance`, or outside England)
are counted in the subtitle.

## What is shown

Small counts are suppressed and all counts rounded *before* anything is
drawn. Saved map files carry their data, so values hidden only by colour
would still be readable; this package never puts them there. Areas are
shown in one of three ways besides their value: **zero**, **suppressed**
(too few to show) and **no data** (missing from your table).

Percentages and rates are worked out from exact counts and then the
counts are rounded, so the counts shown in labels may not divide to give
exactly the percentage shown.

## Interpreting maps of one provider's data

If your data come from one trust, the map partly shows that trust's
catchment. A low rate in an area may mean its residents go to another
provider, not that they are healthier.

## Examples

``` r
patients <- mmm_count_postcodes(example_appointments, postcode, id = patient_id,
                            lookup = example_lookup)
#> ✔ 18,817 of 18,829 rows matched to an MSOA in England.
#> • 2 rows: missing postcode.
#> • 2 rows: not a valid postcode.
#> • 1 row: postcode not found in the lookup.
#> • 2 rows: no fixed abode (ZZ99).
#> • 5 rows: outside England (counted, not mapped).
#> ℹ Counting patients in 364 MSOAs; 227 suppressed because the numbers are small.
mmm_icb_plot(patients, value = n, type = "count", within = "QT1",
         denominator = population, per = 1000)


# Patients within 15 km of Nottingham City Hospital
mmm_icb_plot(patients, value = n, type = "count",
         site = c("City Hospital" = "NG5 1PB"), distance = 15,
         lookup = example_lookup)
```
