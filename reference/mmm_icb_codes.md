# List ICB and sub-ICB codes

Shows the ICBs and sub-ICB locations you can map, with their ODS codes
(such as `"QT1"`) and ONS codes (such as `"E54000060"`). Either code can
be given to `within` in
[`mmm_icb_map()`](https://thomuk.github.io/mapsmapsmaps/reference/mmm_icb_map.md)
and
[`mmm_icb_plot()`](https://thomuk.github.io/mapsmapsmaps/reference/mmm_icb_plot.md).

## Usage

``` r
mmm_icb_codes(search = NULL)
```

## Arguments

- search:

  Optional text to search for in the names, such as `"Nottingham"`. Case
  does not matter.

## Value

A data frame with columns `type` (`"icb"` or `"sicbl"`), `ods_code`,
`ons_code`, `name`, and `icb_ons_code` (the ICB a sub-ICB belongs to).

## Examples

``` r
mmm_icb_codes("Nottingham")
#>    type ods_code  ons_code
#> 1   icb      QT1 E54000060
#> 2 sicbl      02Q E38000008
#> 3 sicbl      52R E38000243
#>                                                       name icb_ons_code
#> 1 NHS Nottingham and Nottinghamshire Integrated Care Board    E54000060
#> 2             NHS Nottingham and Nottinghamshire ICB - 02Q    E54000060
#> 3             NHS Nottingham and Nottinghamshire ICB - 52R    E54000060
```
