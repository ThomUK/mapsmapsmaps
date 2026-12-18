# Example postcode lookup

A small postcode lookup holding only the postcodes in
[example_appointments](https://thomuk.github.io/mapsmapsmaps/reference/example_appointments.md),
plus Nottingham City Hospital (NG5 1PB) to use as a `site`. It lets the
examples run without downloading the full lookup.

## Usage

``` r
example_lookup
```

## Format

A data frame with one row per postcode:

- pcd:

  Postcode in upper case with no spaces.

- lsoa21cd:

  The 2021 LSOA the postcode is in.

- ctry:

  Country: `E` England, `W` Wales, `S` Scotland, `N` Northern Ireland.

- east, north:

  Postcode position, British National Grid, metres.

- live:

  `FALSE` if the postcode has been terminated.

## Source

ONS National Statistics Postcode Lookup, November 2026. Contains OS data
© Crown copyright and database right 2026. Contains Royal Mail data ©
Royal Mail copyright and database right 2026. Source: Office for
National Statistics licensed under the Open Government Licence v3.0.

## Details

Pass it to `lookup` in
[`mmm_count_postcodes()`](https://thomuk.github.io/mapsmapsmaps/reference/mmm_count_postcodes.md),
[`mmm_icb_map()`](https://thomuk.github.io/mapsmapsmaps/reference/mmm_icb_map.md)
or
[`mmm_icb_plot()`](https://thomuk.github.io/mapsmapsmaps/reference/mmm_icb_plot.md).
For your own data, use
[`mmm_download_postcode_lookup()`](https://thomuk.github.io/mapsmapsmaps/reference/mmm_download_postcode_lookup.md)
instead: this lookup will not find most postcodes.
