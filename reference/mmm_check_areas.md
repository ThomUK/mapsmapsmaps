# Check area codes before mapping

Checks that the area codes in your data are 2021 LSOA or MSOA codes that
this package can map, and that none appears twice.

## Usage

``` r
mmm_check_areas(data, area = NULL, level = NULL)
```

## Arguments

- data:

  A data frame with one row per area.

- area:

  The column holding area codes. If not given, the package looks for a
  column of codes starting `E01` (LSOAs) or `E02` (MSOAs).

- level:

  `"lsoa"` or `"msoa"`. If not given, worked out from the codes.

## Value

Invisibly, a list with `level`, `matched`, `unmatched` and `duplicated`
codes. A summary is printed.

## Examples

``` r
d <- data.frame(code = c("E02002890", "E02002890", "E02999999"))
mmm_check_areas(d, area = code)
#> ✔ 1 MSOAs codes match the 2021 boundaries.
#> ✖ 1 codes do not match: E02999999.
#> ✖ 1 codes appear more than once: E02002890.
```
