# mapsmapsmaps

Small-area health maps of an NHS integrated care board (ICB) or sub-ICB,
in a couple of lines of R.

``` r

library(mapsmapsmaps)

example_appointments |>
  mmm_count_postcodes(postcode, lookup = example_lookup) |>
  mmm_icb_map(value = n, type = "count", within = "QT1")
```

Documentation: <https://thomuk.github.io/mapsmapsmaps/>

- Maps an ICB or sub-ICB, shaded by LSOA or MSOA, with friendly area
  names.
- Counts patients or records from raw postcodes **on your computer**:
  postcodes are never sent to a website or web service.
- Hides small numbers and rounds counts **by default**, before anything
  is drawn.
- Interactive maps with
  [`mmm_icb_map()`](https://thomuk.github.io/mapsmapsmaps/reference/mmm_icb_map.md)
  (leaflet), and static maps for Word, PowerPoint and PDF with
  [`mmm_icb_plot()`](https://thomuk.github.io/mapsmapsmaps/reference/mmm_icb_plot.md)
  (ggplot2). Both take the same arguments and always agree.
- Works offline. No background map tiles unless you ask for them.

![Example map of made-up data](reference/figures/README-example.png)

Example map of made-up data

*Made-up data.*

## Install

``` r

# install.packages("remotes")
remotes::install_github("ThomUK/mapsmapsmaps")
```

To count postcodes, download the ONS postcode lookup once per computer
(about 185 MB):

``` r

library(mapsmapsmaps)
mmm_download_postcode_lookup()
```

No internet on that computer? Download the NSPL zip file elsewhere, copy
it across, and use
`mmm_download_postcode_lookup(file = "NSPL_NOV_2026.zip")`.

## Quick start

This runs as it is, using made-up data that comes with the package.

``` r

library(mapsmapsmaps)

# 1. Find your ICB or sub-ICB code
mmm_icb_codes("Nottingham")

# 2. Look at the example data: one row per booked appointment
example_appointments
#>   appointment_id patient_id postcode appointment_date dna
#>   A0000001       P117164    S81 0DP  2026-04-01       FALSE
#>   A0000002       P517714    NG15 9GR 2026-04-01       FALSE
#>   ... 18,829 rows in all

# 3. Count patients by MSOA from their postcodes
patients <- mmm_count_postcodes(example_appointments, postcode, id = patient_id,
                            lookup = example_lookup)
#> ✔ 18,817 of 18,829 rows matched to an MSOA in England.
#> • 2 rows: missing postcode.
#> ...
patients
#>   area_code area_name                    n suppressed
#>   E02001510 Royston East & Carlton      NA TRUE
#>   ...
#>   E02002869 Bulwell North               32 FALSE
#>   ...

# 4. Interactive map: patients per 1,000 residents
mmm_icb_map(patients, value = n, type = "count", within = "QT1",
        denominator = population, per = 1000)

# 5. DNA rate per booked appointment
dna <- mmm_count_postcodes(example_appointments, postcode, flag = dna,
                       lookup = example_lookup)
mmm_icb_map(dna, value = proportion, type = "proportion", within = "QT1")

# 6. Static map of patients within 15 km of a hospital, for Word or PowerPoint
mmm_icb_plot(patients, value = n, type = "count",
         site = c("City Hospital" = "NG5 1PB"), distance = 15,
         lookup = example_lookup)
```

`example_lookup` only knows the postcodes in the example data. With your
own data, run
[`mmm_download_postcode_lookup()`](https://thomuk.github.io/mapsmapsmaps/reference/mmm_download_postcode_lookup.md)
once, then leave out `lookup`.

## Using your own data

**Raw records**, for
[`mmm_count_postcodes()`](https://thomuk.github.io/mapsmapsmaps/reference/mmm_count_postcodes.md):
one row per patient, appointment or other record, with the postcode in a
column. Column names can be anything, and other columns are ignored
unless you name them.

| patient_id | postcode | dna   |
|------------|----------|-------|
| P939316    | NG7 3LJ  | FALSE |
| P626519    | ng24 9hw | TRUE  |
| P626519    | NG249HW  | FALSE |

- `mmm_count_postcodes(data, postcode)` counts rows: 3 appointments.
- `mmm_count_postcodes(data, postcode, id = patient_id)` counts
  patients: 2.
- `mmm_count_postcodes(data, postcode, flag = dna)` gives DNAs out of
  booked appointments: 1 out of 3.

Case and spacing in postcodes do not matter. Read a file in with, for
example, `my_data <- read.csv("appointments.csv")`.

**Already counted by area**: skip
[`mmm_count_postcodes()`](https://thomuk.github.io/mapsmapsmaps/reference/mmm_count_postcodes.md)
and pass your table straight to
[`mmm_icb_map()`](https://thomuk.github.io/mapsmapsmaps/reference/mmm_icb_map.md)
or
[`mmm_icb_plot()`](https://thomuk.github.io/mapsmapsmaps/reference/mmm_icb_plot.md).
It needs one row per area, with 2021 MSOA codes (starting `E02`) or LSOA
codes (starting `E01`):

| msoa_code | dna | booked |
|-----------|-----|--------|
| E02002868 | 35  | 425    |
| E02002869 | 41  | 398    |

``` r

mmm_icb_map(my_table, value = dna, type = "count", within = "QT1",
        denominator = booked, per = 1000)   # DNAs per 1,000 booked slots
```

`type` is always required: `"count"`, `"proportion"` (0 to 1) or
`"percent"` (0 to 100). The package never guesses, because 0.4 could be
either a proportion or a percentage below 1%.

See
[`vignette("mapsmapsmaps")`](https://thomuk.github.io/mapsmapsmaps/articles/mapsmapsmaps.md)
for a full walk-through.

## Small numbers

By default:

- counts below **7** are suppressed;
- zeros are suppressed;
- counts are rounded to the nearest **5**.

Rates and percentages are worked out from the exact counts first, then
the counts are rounded. Nothing unsuppressed or unrounded is ever passed
to the map, so a saved map file cannot reveal hidden values.

These defaults should be confirmed by your local information governance
team. Change them for a session with
`options(mapsmapsmaps.suppress_below = 10)`, or for one map with
`suppress_below = 10`. Turning them off needs an explicit
`suppress_below = NULL`. See
[`?disclosure`](https://thomuk.github.io/mapsmapsmaps/reference/disclosure.md).

Suppression does not stop a hidden number being worked out by
subtraction from a total published elsewhere.

## Reading the maps

If your data come from one trust, the map partly shows that trust’s
catchment: a low rate may mean people go elsewhere, not that they are
healthier.

## Data

Boundaries are 2021 LSOAs and MSOAs with ICBs and sub-ICBs as at April
2026, from the ONS; MSOA names are from the House of Commons Library;
populations are ONS mid-2025 estimates. See
[`inst/DATA-LICENCES.md`](https://thomuk.github.io/mapsmapsmaps/inst/DATA-LICENCES.md)
for sources, licences and required attribution. Scripts that build the
data are in `data-raw/`.

## Licence

Code: MIT. Data: see above.
