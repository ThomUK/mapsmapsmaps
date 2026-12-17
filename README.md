# mapsmapsmaps

Small-area health maps of an NHS integrated care board (ICB) or sub-ICB, in
a couple of lines of R.

```r
patients |>
  count_postcodes(postcode, level = "msoa") |>
  icb_map(value = n, type = "count", within = "QT1")
```

- Maps an ICB or sub-ICB, shaded by LSOA or MSOA, with friendly area names.
- Counts patients or records from raw postcodes **on your computer**: postcodes
  are never sent to a website or web service.
- Hides small numbers and rounds counts **by default**, before anything is
  drawn.
- Interactive maps with `icb_map()` (leaflet), and static maps for Word,
  PowerPoint and PDF with `icb_plot()` (ggplot2). Both take the same
  arguments and always agree.
- Works offline. No background map tiles unless you ask for them.

![Example map of made-up data](man/figures/README-example.png)

*Made-up data.*

## Install

```r
# install.packages("remotes")
remotes::install_github("ThomUK/mapsmapsmaps")
```

To count postcodes, download the ONS postcode lookup once per computer (about
185 MB):

```r
library(mapsmapsmaps)
download_postcode_lookup()
```

No internet on that computer? Download the NSPL zip file elsewhere, copy it
across, and use `download_postcode_lookup(file = "NSPL_NOV_2026.zip")`.

## Quick start

```r
library(mapsmapsmaps)

# Find your ICB or sub-ICB code
icb_codes("Nottingham")

# Count patients by MSOA from postcodes
counts <- count_postcodes(patients, postcode, id = nhs_number)

# Interactive map: rate per 1,000 residents
icb_map(counts, value = n, type = "count", within = "QT1",
        denominator = population, per = 1000)

# Static map of patients within 20 km of a hospital
icb_plot(counts, value = n, type = "count",
         site = c("City Hospital" = "NG5 1PB"), distance = 20)
```

`type` is always required: `"count"`, `"proportion"` (0 to 1) or `"percent"`
(0 to 100). The package never guesses, because 0.4 could be either a
proportion or a percentage below 1%.

See `vignette("mapsmapsmaps")` for a full walk-through.

## Small numbers

By default:

- counts below **7** are suppressed;
- zeros are suppressed;
- counts are rounded to the nearest **5**.

Rates and percentages are worked out from the exact counts first, then the
counts are rounded. Nothing unsuppressed or unrounded is ever passed to the
map, so a saved map file cannot reveal hidden values.

These defaults should be confirmed by your local information governance
team. Change them for a session with
`options(mapsmapsmaps.suppress_below = 10)`, or for one map with
`suppress_below = 10`. Turning them off needs an explicit
`suppress_below = NULL`. See `?disclosure`.

Suppression does not stop a hidden number being worked out by subtraction
from a total published elsewhere.

## Reading the maps

If your data come from one trust, the map partly shows that trust's
catchment: a low rate may mean people go elsewhere, not that they are
healthier.

## Data

Boundaries are 2021 LSOAs and MSOAs with ICBs and sub-ICBs as at April 2026,
from the ONS; MSOA names are from the House of Commons Library; populations
are ONS mid-2025 estimates. See
[`inst/DATA-LICENCES.md`](inst/DATA-LICENCES.md) for sources, licences and
required attribution. Scripts that build the data are in `data-raw/`.

## Licence

Code: MIT. Data: see above.
