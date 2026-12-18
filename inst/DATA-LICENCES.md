# Data bundled with mapsmapsmaps

The package code is MIT licensed. The data below keeps its own terms.
Maps made with the package show the required attribution in their footnote.

| Data | Source | Licence | Attribution |
|---|---|---|---|
| LSOA and MSOA boundaries (December 2021), super generalised clipped (BSC) | ONS Open Geography Portal | Open Government Licence v3.0 | Source: Office for National Statistics licensed under the Open Government Licence v.3.0. Contains OS data © Crown copyright and database right 2026. |
| LSOA (2021) to Sub ICB Location to ICB to NHS England Region to LAD (April 2026) lookup | ONS Open Geography Portal | Open Government Licence v3.0 | Source: Office for National Statistics licensed under the Open Government Licence v.3.0. |
| Area centres, derived from the National Statistics Postcode Lookup (November 2026) | ONS Open Geography Portal | Open Government Licence v3.0, with Royal Mail and OS terms for postcode data | Contains OS data © Crown copyright and database right 2026. Contains Royal Mail data © Royal Mail copyright and database right 2026. Source: Office for National Statistics licensed under the Open Government Licence v.3.0. |
| Lower layer Super Output Area population estimates, mid-2025 (published December 2026) | ONS | Open Government Licence v3.0 | Source: Office for National Statistics licensed under the Open Government Licence v.3.0. |
| MSOA Names 2021, version 2.3 (13 February 2026) | House of Commons Library | Open Parliament Licence v3.0 | Contains Parliamentary information licensed under the Open Parliament Licence v3.0. |

The postcode lookup used by `mmm_count_postcodes()` is not bundled. It is
downloaded by `mmm_download_postcode_lookup()` from the ONS National
Statistics Postcode Lookup, under the same terms as the area centres above.

## Notes on derived data

- **Area centres** are the mean position of each area's live residential
  (small user) postcodes in the NSPL. The ONS 2021 population-weighted
  centroids were not available on the Open Geography Portal when the data
  was built. These centres are used only for the `distance` filter.
- **LSOA friendly names** combine the parent MSOA's House of Commons
  Library name with the LSOA's ONS suffix, for example "Bulwell North
  002B". There is no national set of LSOA names.
- **MSOAs crossing a sub-ICB boundary** (22 in England, 5 of which cross an
  ICB boundary) are assigned wholly to the sub-ICB holding most of their
  population.
- **Population age bands** are 0 to 15, 16 to 64, and 65 and over, summed
  from the ONS broad age groups.

The scripts that build the data are in `data-raw/` in the source
repository.
