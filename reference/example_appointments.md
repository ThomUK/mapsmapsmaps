# Example appointments (made up)

A made-up table of outpatient appointments, laid out the way
[`mmm_count_postcodes()`](https://thomuk.github.io/mapsmapsmaps/reference/mmm_count_postcodes.md)
expects: **one row per record**, here one row per booked appointment.
Use it to try the package without real patient data.

## Usage

``` r
example_appointments
```

## Format

A tibble with 18,829 rows (6,000 patients) and 5 columns:

- appointment_id:

  Made-up appointment reference.

- patient_id:

  Made-up patient identifier. In real data this might be an NHS number
  or a pseudonymised id. Give it to `id` to count each patient once.

- postcode:

  The patient's home postcode, as text. Case and spacing do not matter.

- appointment_date:

  Made-up appointment date (a `Date`).

- dna:

  `TRUE` if the patient did not attend, otherwise `FALSE`. Give it to
  `flag` to get the DNA rate per booked appointment.

## Details

Everything about the "patients" is invented: ids, dates and attendance.
The postcodes are real postcodes, mostly in Nottingham and
Nottinghamshire, picked at random. A few rows have the problems real
data has: mixed case, missing spaces, missing or invalid postcodes, no
fixed abode (`ZZ99`) codes, patients living in neighbouring ICBs, and
three in Wales or Scotland. Missed appointments are made more likely
near Nottingham city centre so the maps have a pattern to show.

Your own data can have any column names and any other columns. Only the
columns you name in
[`mmm_count_postcodes()`](https://thomuk.github.io/mapsmapsmaps/reference/mmm_count_postcodes.md)
are used.

## See also

[example_lookup](https://thomuk.github.io/mapsmapsmaps/reference/example_lookup.md)
to count these postcodes without downloading the full postcode lookup.

## Examples

``` r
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
mmm_count_postcodes(example_appointments, postcode, lookup = example_lookup)
#> ✔ 18,817 of 18,829 rows matched to an MSOA in England.
#> • 2 rows: missing postcode.
#> • 2 rows: not a valid postcode.
#> • 1 row: postcode not found in the lookup.
#> • 2 rows: no fixed abode (ZZ99).
#> • 5 rows: outside England (counted, not mapped).
#> ℹ Counting records in 364 MSOAs; 200 suppressed because the numbers are small.
#> # A tibble: 364 × 4
#>    area_code area_name                     n suppressed
#>    <chr>     <chr>                     <int> <lgl>     
#>  1 E02001510 Royston East & Carlton       12 FALSE     
#>  2 E02001511 Shafton & Upper Cudworth     NA TRUE      
#>  3 E02001512 Mapplewell & Staincross      NA TRUE      
#>  4 E02001513 Darton & Kexborough          NA TRUE      
#>  5 E02001517 Monk Bretton                 NA TRUE      
#>  6 E02001518 Honeywell                     9 FALSE     
#>  7 E02001521 Barnsley Town & Park Road    NA TRUE      
#>  8 E02001523 Ardsley & Stairfoot          NA TRUE      
#>  9 E02001525 Worsbrough Common            NA TRUE      
#> 10 E02001528 Darfield & Great Houghton    NA TRUE      
#> # ℹ 354 more rows
```
