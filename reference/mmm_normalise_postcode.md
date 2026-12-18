# Normalise postcodes

Converts postcodes to upper case and removes all spaces, so that
`"ng1 1aa"`, `"NG11AA"` and `"NG1 1AA"` all match.

## Usage

``` r
mmm_normalise_postcode(x)
```

## Arguments

- x:

  A character vector of postcodes.

## Value

A character vector the same length as `x`.

## Examples

``` r
mmm_normalise_postcode(c("ng1 1aa", " NG1  1AA ", NA))
#> [1] "NG11AA" "NG11AA" NA      
```
