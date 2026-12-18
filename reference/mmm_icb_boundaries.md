# Get the map boundaries

Returns the LSOA or MSOA boundaries this package uses, as a plain `sf`
object, for your own maps or analysis.

## Usage

``` r
mmm_icb_boundaries(within = NULL, level = c("msoa", "lsoa"))
```

## Arguments

- within:

  Optional ICB or sub-ICB code to keep only its areas. See
  [`mmm_icb_codes()`](https://thomuk.github.io/mapsmapsmaps/reference/mmm_icb_codes.md).

- level:

  `"msoa"` (default) or `"lsoa"`.

## Value

An `sf` data frame with one row per area: code, friendly name, sub-ICB
and ICB codes, area centre (`ctr_e`, `ctr_n`), and mid-2025 resident
population in total and by broad age band.

## Details

Boundaries are the ONS December 2021 LSOAs and MSOAs, super generalised
and clipped to the coastline. Each area's ICB and sub-ICB is from the
ONS April 2026 lookup. The 22 MSOAs that cross a sub-ICB boundary are
assigned wholly to the sub-ICB holding most of their population, and
marked in `crosses_boundary`.

Coordinates are British National Grid (EPSG:27700). Use
`sf::st_transform(x, 4326)` for longitude and latitude.

## Examples

``` r
notts <- mmm_icb_boundaries("QT1")
nrow(notts)
#> [1] 137
```
