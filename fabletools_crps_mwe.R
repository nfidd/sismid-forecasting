## ---------------------------------------------------------------------------
## Minimal reproducible example
##
## fabletools::CRPS() greatly over-estimates CRPS for power-transformed
## (e.g. sqrt / fourth-root) forecast distributions.
## It is correct for untransformed (Normal) and log-transformed forecasts.
##
## Ground truth = CRPS of the SAME forecast distribution, estimated from its own
## samples via scoringRules::crps_sample(). (This also agrees with direct
## numerical integration of the CRPS definition and with closed-form
## Normal/lognormal CRPS.)
## ---------------------------------------------------------------------------
suppressMessages({library(fable); library(tsibble); library(dplyr)})

set.seed(1)
n   <- 100
y   <- rnorm(n, mean = 2.5, sd = 0.35)^2      # simple, positive, right-skewed series
dat <- tsibble(t = seq_len(n), y = y, index = t)

obs <- 6                                       # value to score the 1-step forecast against

fit <- dat |> model(
  none = RW(y),          # Normal forecast   (control)
  log  = RW(log(y)),     # log transform     (control)
  sqrt = RW(sqrt(y))     # power transform   (affected)
)
fc <- forecast(fit, h = 1)

res <- lapply(c("none", "log", "sqrt"), function(m) {
  D <- fc |> filter(.model == m) |> pull(y)    # length-1 distribution vector
  set.seed(1)
  data.frame(
    model           = m,
    fabletools_CRPS = fabletools::CRPS(D, obs),
    sample_truth    = scoringRules::crps_sample(obs, distributional::generate(D, 1e6)[[1]])
  )
})
res <- do.call(rbind, res); res$ratio <- res$fabletools_CRPS / res$sample_truth
print(res, digits = 4, row.names = FALSE)

cat(sprintf("\nfable %s / fabletools %s / distributional %s / %s\n",
    packageVersion("fable"), packageVersion("fabletools"),
    packageVersion("distributional"), R.version.string))

## Expected output (fable 0.5.0 / fabletools 0.8.0 / distributional 0.5.0):
##
##  model fabletools_CRPS sample_truth  ratio
##   none          0.5790       0.5790 0.9999   # correct
##    log          0.5263       0.5258 1.0009   # correct
##   sqrt          2.8696       0.5418 5.2967   # ~5.3x too large  <-- bug
