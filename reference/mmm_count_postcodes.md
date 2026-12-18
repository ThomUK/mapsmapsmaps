# Count patients or records by area from postcodes

Matches postcodes to LSOAs or MSOAs **on your computer**, using the ONS
postcode lookup, and counts them by area. Postcodes are never sent to a
website or web service.

## Usage

``` r
mmm_count_postcodes(
  data,
  postcode,
  level = c("msoa", "lsoa"),
  id = NULL,
  flag = NULL,
  suppress_below = mmm_default_suppress_below(),
  suppress_zeros = mmm_default_suppress_zeros(),
  lookup = NULL,
  quiet = FALSE
)
```

## Arguments

- data:

  A data frame with one row per record, such as one row per patient or
  per appointment, and a column of postcodes. See "What your data should
  look like" below, and
  [example_appointments](https://thomuk.github.io/mapsmapsmaps/reference/example_appointments.md)
  for a made-up example.

- postcode:

  The column holding postcodes, such as `postcode` or `"postcode"`. Case
  and spacing do not matter. Terminated postcodes are matched as well as
  live ones.

- level:

  `"msoa"` (the default) or `"lsoa"`. MSOAs are bigger (about 8,000
  people each) and LSOAs smaller (about 1,600 people each). Smaller
  areas mean more small numbers, so more suppression.

- id:

  Optional column holding a patient identifier, such as an NHS number or
  a pseudonymised id. If given, each patient is counted once per area,
  and the counts are labelled "patients". If not, every row counts once,
  so a postcode appearing on three rows counts three times, and the
  counts are labelled "records". If the same patient appears with
  postcodes in two different areas, they are counted once in each area,
  and a message says how many patients this affected.

- flag:

  Optional column of `TRUE`/`FALSE` values, such as whether an
  appointment was missed. If given, the result has a numerator (rows or
  patients flagged `TRUE`), a denominator (all rows or patients) and the
  proportion. With `id`, a patient counts in the numerator if *any* of
  their rows is `TRUE` ("patients with at least one missed
  appointment"). Without `id`, each row counts ("missed appointments out
  of all appointments"). Rows where `flag` is missing are left out and
  reported.

- suppress_below:

  Counts below this number are hidden. The default is set by
  [`mmm_default_suppress_below()`](https://thomuk.github.io/mapsmapsmaps/reference/disclosure.md).
  Use `NULL` to turn suppression off.

- suppress_zeros:

  Hide zeros too? The default is set by
  [`mmm_default_suppress_zeros()`](https://thomuk.github.io/mapsmapsmaps/reference/disclosure.md).

- lookup:

  Where to find the postcode lookup. Leave as `NULL` to use the copy
  saved by
  [`mmm_download_postcode_lookup()`](https://thomuk.github.io/mapsmapsmaps/reference/mmm_download_postcode_lookup.md),
  or give the path to an NSPL zip or CSV file. The examples use the
  small
  [example_lookup](https://thomuk.github.io/mapsmapsmaps/reference/example_lookup.md).

- quiet:

  If `TRUE`, the summary of how many postcodes matched is not printed.

## Value

A table with one row per area, with columns:

- `area_code`, `area_name`: the area's ONS code and friendly name.

- `n`: the count, or, if `flag` is given, `numerator`, `denominator` and
  `proportion`.

- `suppressed`: `TRUE` where the counts are hidden because they are
  small. Hidden counts are `NA`.

Counts are **not rounded** here, so that proportions are worked out from
exact numbers.
[`mmm_icb_map()`](https://thomuk.github.io/mapsmapsmaps/reference/mmm_icb_map.md)
and
[`mmm_icb_plot()`](https://thomuk.github.io/mapsmapsmaps/reference/mmm_icb_plot.md)
round counts before drawing. If you share this table directly, round it
first with your own rules.

## What your data should look like

One row per record, with the postcode in its own column. Other columns
are ignored unless you name them in `id` or `flag`. Column names can be
anything. For example:

      patient_id postcode  dna
      P939316    NG7 3LJ   FALSE
      P626519    ng24 9hw  TRUE
      P626519    NG249HW   FALSE

Here the counts would be:

- `mmm_count_postcodes(data, postcode)`: 3 records (appointments).

- `mmm_count_postcodes(data, postcode, id = patient_id)`: 2 patients.

- `mmm_count_postcodes(data, postcode, flag = dna)`: 1 DNA out of 3
  booked appointments.

If your data is already counted by area, skip this function and pass
your table straight to
[`mmm_icb_map()`](https://thomuk.github.io/mapsmapsmaps/reference/mmm_icb_map.md)
or
[`mmm_icb_plot()`](https://thomuk.github.io/mapsmapsmaps/reference/mmm_icb_plot.md).

## Suppression with `flag`

An area's row is hidden if the numerator, the denominator, or the
difference between them is below `suppress_below`. Otherwise someone
could work out a small number from the other two.

## Postcodes not counted

A summary is printed of rows that were not counted, and why: missing
postcode, not a valid postcode, not found in the lookup, no fixed abode
(`ZZ99` codes), or outside England. The summary only ever shows numbers
of rows, never postcodes or ids.

## Examples

``` r
# Made-up appointments, and a small lookup that covers their postcodes.
# With real data, run mmm_download_postcode_lookup() once and leave out
# `lookup`.
head(example_appointments)
#> # A tibble: 6 × 5
#>   appointment_id patient_id postcode appointment_date dna  
#>   <chr>          <chr>      <chr>    <date>           <lgl>
#> 1 A0000001       P117164    S81 0DP  2026-04-01       FALSE
#> 2 A0000002       P517714    NG15 9GR 2026-04-01       FALSE
#> 3 A0000003       P879019    NG19 8HL 2026-04-01       FALSE
#> 4 A0000004       P152774    NG19 9PG 2026-04-01       FALSE
#> 5 A0000005       P605275    NG17 7JP 2026-04-01       FALSE
#> 6 A0000006       P962476    NG12 2AR 2026-04-01       TRUE 

# Patients per MSOA
mmm_count_postcodes(example_appointments, postcode, id = patient_id,
                lookup = example_lookup)
#> ✔ 18,817 of 18,829 rows matched to an MSOA in England.
#> • 2 rows: missing postcode.
#> • 2 rows: not a valid postcode.
#> • 1 row: postcode not found in the lookup.
#> • 2 rows: no fixed abode (ZZ99).
#> • 5 rows: outside England (counted, not mapped).
#> ℹ Counting patients in 364 MSOAs; 227 suppressed because the numbers are small.
#> # A tibble: 364 × 4
#>    area_code area_name                     n suppressed
#>    <chr>     <chr>                     <int> <lgl>     
#>  1 E02001510 Royston East & Carlton       NA TRUE      
#>  2 E02001511 Shafton & Upper Cudworth     NA TRUE      
#>  3 E02001512 Mapplewell & Staincross      NA TRUE      
#>  4 E02001513 Darton & Kexborough          NA TRUE      
#>  5 E02001517 Monk Bretton                 NA TRUE      
#>  6 E02001518 Honeywell                    NA TRUE      
#>  7 E02001521 Barnsley Town & Park Road    NA TRUE      
#>  8 E02001523 Ardsley & Stairfoot          NA TRUE      
#>  9 E02001525 Worsbrough Common            NA TRUE      
#> 10 E02001528 Darfield & Great Houghton    NA TRUE      
#> # ℹ 354 more rows

# DNA rate per booked appointment
mmm_count_postcodes(example_appointments, postcode, flag = dna,
                lookup = example_lookup)
#> ✔ 18,817 of 18,829 rows matched to an MSOA in England.
#> • 2 rows: missing postcode.
#> • 2 rows: not a valid postcode.
#> • 1 row: postcode not found in the lookup.
#> • 2 rows: no fixed abode (ZZ99).
#> • 5 rows: outside England (counted, not mapped).
#> ℹ Counting records in 364 MSOAs; 257 suppressed because the numbers are small.
#> # A tibble: 364 × 6
#>    area_code area_name               numerator denominator proportion suppressed
#>    <chr>     <chr>                       <int>       <int>      <dbl> <lgl>     
#>  1 E02001510 Royston East & Carlton         NA          NA         NA TRUE      
#>  2 E02001511 Shafton & Upper Cudwor…        NA          NA         NA TRUE      
#>  3 E02001512 Mapplewell & Staincross        NA          NA         NA TRUE      
#>  4 E02001513 Darton & Kexborough            NA          NA         NA TRUE      
#>  5 E02001517 Monk Bretton                   NA          NA         NA TRUE      
#>  6 E02001518 Honeywell                      NA          NA         NA TRUE      
#>  7 E02001521 Barnsley Town & Park R…        NA          NA         NA TRUE      
#>  8 E02001523 Ardsley & Stairfoot            NA          NA         NA TRUE      
#>  9 E02001525 Worsbrough Common              NA          NA         NA TRUE      
#> 10 E02001528 Darfield & Great Hough…        NA          NA         NA TRUE      
#> # ℹ 354 more rows
```
