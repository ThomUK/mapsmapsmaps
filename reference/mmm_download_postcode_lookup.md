# Download the postcode lookup

Downloads the ONS National Statistics Postcode Lookup (NSPL, November
2026), keeps only the columns this package needs, and saves a small copy
on your computer. You only need to do this once per computer.

## Usage

``` r
mmm_download_postcode_lookup(
  file = NULL,
  dir = tools::R_user_dir("mapsmapsmaps", "cache"),
  overwrite = FALSE
)
```

## Arguments

- file:

  Optional path to an NSPL zip or CSV file you already have. If `NULL`,
  the file is downloaded from the ONS.

- dir:

  Folder to save the lookup in. The default is a folder that R uses for
  package caches on your computer.

- overwrite:

  Replace a lookup already saved? Default `FALSE`.

## Value

The path to the saved lookup, invisibly.

## Details

The download is about 185 MB. It contains only postcodes and the areas
they belong to; **no patient data is ever sent anywhere**. Matching
patient postcodes happens on your computer.

If your computer cannot reach the internet, download the NSPL zip file
on another computer from the ONS Open Geography Portal, copy it across,
and run
`mmm_download_postcode_lookup(file = "path/to/NSPL_NOV_2026.zip")`.
Alternatively, pass the file straight to
`mmm_count_postcodes(lookup = )`.

## Examples

``` r
if (FALSE) { # \dontrun{
mmm_download_postcode_lookup()
} # }
```
