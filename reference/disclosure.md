# Disclosure control settings

These functions give the settings that
[`mmm_count_postcodes()`](https://thomuk.github.io/mapsmapsmaps/reference/mmm_count_postcodes.md),
[`mmm_icb_map()`](https://thomuk.github.io/mapsmapsmaps/reference/mmm_icb_map.md)
and
[`mmm_icb_plot()`](https://thomuk.github.io/mapsmapsmaps/reference/mmm_icb_plot.md)
use when you do not say otherwise. The package defaults are to suppress
counts below 7, suppress zeros, and round counts to the nearest 5. Your
local information governance team should confirm these.

## Usage

``` r
mmm_default_suppress_below()

mmm_default_round_to()

mmm_default_suppress_zeros()
```

## Value

`mmm_default_suppress_below()` and `mmm_default_round_to()` return a
number, or `NULL` if turned off. `mmm_default_suppress_zeros()` returns
`TRUE` or `FALSE`.

## Details

Change them for the rest of your R session with
[`options()`](https://rdrr.io/r/base/options.html):

    options(
      mapsmapsmaps.suppress_below = 10,
      mapsmapsmaps.round_to = 5,
      mapsmapsmaps.suppress_zeros = TRUE
    )

Or change them for one map by passing `suppress_below`, `round_to` or
`suppress_zeros` to the function. Arguments win over options.

To turn suppression or rounding off you must say so explicitly, with
`suppress_below = NULL` or `round_to = NULL`.

## What suppression does not protect against

Suppression hides small numbers in each area, but a hidden value can
sometimes be worked out by subtraction. For example, if you also publish
the total for the whole ICB, someone can subtract every visible area
from it. This package does not hide extra areas to prevent that
("secondary suppression"). Rounding makes subtraction less exact, but
think about what else you are publishing alongside the map.

## Examples

``` r
mmm_default_suppress_below()
#> [1] 7
mmm_default_round_to()
#> [1] 5
mmm_default_suppress_zeros()
#> [1] TRUE
```
