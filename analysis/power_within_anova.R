# =============================================================================
# Power analysis: 2-condition within-subjects (repeated-measures) ANOVA
# =============================================================================
#
# Design (from planning):
#   - One within-subjects factor with 2 levels  -> equivalent to a paired t-test
#   - Clean design: balanced, normal residuals, complete data
#   - Effect specified via Cohen's benchmarks: small/medium/large
#   - Sensitivity over the correlation between conditions r in {0.3..0.7}
#   - Solve for N at target power = .80, two-sided alpha = .05
#
# Why simulation/Superpower instead of an Mplus Monte Carlo:
#   For a clean within design, power has a known noncentral-F/t solution.
#   Superpower::ANOVA_exact() returns it WITHOUT Monte Carlo noise, and it
#   correctly accounts for the between-condition correlation r, which is the
#   thing a naive between-subjects formula gets wrong. An Mplus Monte Carlo
#   would only approximate, with simulation error, the same quantity.
#
# Key fact this script makes explicit:
#   Power for the paired comparison depends on the *difference-score* effect
#       dz = d / sqrt(2 * (1 - r))
#   where d is the raw between-condition standardized mean difference. Higher r
#   shrinks the SD of the difference scores -> larger dz -> more power -> smaller N.
# =============================================================================

## ---- Dependencies -----------------------------------------------------------
pkgs <- c("Superpower", "pwr")
to_install <- pkgs[!pkgs %in% rownames(installed.packages())]
if (length(to_install)) install.packages(to_install, repos = "https://cloud.r-project.org")
library(Superpower)
library(pwr)

set.seed(20260609)  # only relevant if you switch to ANOVA_power() (simulation)

## ---- Parameters (EDIT THESE for your real study) ----------------------------
# Cohen's benchmarks for the RAW between-condition d. Replace with your own
# expected means/SD once you have a pilot or literature estimate.
effects <- c(small = 0.20, medium = 0.50, large = 0.80)
sd      <- 1                       # common SD per condition (d is on this scale)
rs      <- seq(0.3, 0.7, by = 0.1) # correlation between the two conditions
alpha   <- 0.05
target  <- 0.80
n_max   <- 100000                  # safety cap when searching for N

## ---- Power for one (d, r, n) cell via Superpower (exact) ---------------------
power_cell <- function(d, r, n) {
  # 2 conditions with means (0, d*sd): difference equals d in SD units.
  des <- ANOVA_design(
    design   = "2w",
    n        = n,
    mu       = c(0, d * sd),
    sd       = sd,
    r        = r,
    plot     = FALSE
  )
  res <- suppressMessages(ANOVA_exact(des, alpha_level = alpha, verbose = FALSE))
  res$main_results$power / 100   # Superpower reports power as a percentage
}

## ---- Solve for smallest N reaching target power -----------------------------
required_n <- function(d, r) {
  n <- 2
  while (n < n_max && power_cell(d, r, n) < target * 100 / 100) n <- n + 1
  n
}

## ---- Build the N table ------------------------------------------------------
grid <- expand.grid(effect = names(effects), r = rs,
                    stringsAsFactors = FALSE)
grid$d        <- effects[grid$effect]
grid$dz       <- grid$d / sqrt(2 * (1 - grid$r))
grid$n_super  <- mapply(required_n, grid$d, grid$r)

# Analytic cross-check: paired t-test on the difference-score effect dz.
grid$n_pwr <- mapply(function(dz) {
  ceiling(pwr.t.test(d = dz, power = target, sig.level = alpha,
                     type = "paired", alternative = "two.sided")$n)
}, grid$dz)

cat("\nRequired N (subjects) for", target * 100, "% power, two-sided alpha =", alpha, "\n")
cat("2-condition within ANOVA == paired t-test; dz = d / sqrt(2(1-r))\n\n")
print(reshape(grid[c("effect", "r", "n_super")],
              idvar = "effect", timevar = "r", direction = "wide"),
      row.names = FALSE)

cat("\nFull grid (Superpower vs analytic pwr cross-check):\n")
print(grid[c("effect", "r", "d", "dz", "n_super", "n_pwr")], row.names = FALSE)

## ---- Plot: required N by correlation, one line per effect size --------------
# Recompute on a finer r grid for a smooth curve, then plot on a log-y axis so
# small and large effects are both legible on one panel.
r_fine <- seq(0.3, 0.7, by = 0.05)
plot_grid <- expand.grid(effect = names(effects), r = r_fine,
                         stringsAsFactors = FALSE)
plot_grid$d  <- effects[plot_grid$effect]
plot_grid$dz <- plot_grid$d / sqrt(2 * (1 - plot_grid$r))
plot_grid$n  <- mapply(function(dz) {
  ceiling(pwr.t.test(d = dz, power = target, sig.level = alpha,
                     type = "paired", alternative = "two.sided")$n)
}, plot_grid$dz)

png("analysis/power_within_anova.png", width = 1200, height = 780, res = 150)
cols <- c("small" = "#4C72B0", "medium" = "#DD8452", "large" = "#55A868")
labels <- names(effects)
plot(NA, xlim = range(r_fine), ylim = range(plot_grid$n), log = "y",
     xlab = "Correlation between conditions, r",
     ylab = "Required N (subjects) - log scale",
     main = sprintf("Required N for %d%% power, two-sided alpha = %.2f\n2-condition within-subjects ANOVA (paired)",
                    target * 100, alpha))
grid(lty = 3)
for (lab in labels) {
  sub <- plot_grid[plot_grid$effect == lab, ]
  key <- sub("(small|medium|large).*", "\\1", lab)
  lines(sub$r, sub$n, col = cols[key], lwd = 2, type = "b", pch = 19)
}
legend("topright", legend = labels, col = cols, lwd = 2, pch = 19,
       bty = "n", title = "Effect size (raw d)")
dev.off()

## ---- Optional: power curve over N for each correlation (medium effect) -------
# Uncomment to visualise power as a function of N at the medium benchmark.
# des <- ANOVA_design(design = "2w", n = 10, mu = c(0, 0.5), sd = 1, r = 0.5,
#                     plot = FALSE)
# plot_power(des, min_n = 10, max_n = 80, desired_power = 80)
