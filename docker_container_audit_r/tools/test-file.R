test <- commandArgs(trailingOnly = TRUE)[[1L]]
testthat::test_file(test, reporter = "summary", stop_on_failure = TRUE)
