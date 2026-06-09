# Power analysis — 2-condition within-subjects ANOVA

A 2-level repeated-measures ANOVA is mathematically the **paired *t*-test**, so
power is driven by the *difference-score* effect

```
dz = d / sqrt(2 * (1 - r))
```

where `d` is the raw between-condition Cohen's *d* and `r` is the correlation
between the two conditions. Higher `r` → smaller SD of the difference scores →
larger `dz` → more power → smaller required *N*.

`Superpower::ANOVA_exact()` returns this power **without Monte Carlo noise**,
which is why it's preferable to an Mplus Monte Carlo for a clean design.

## Required N for 80% power (two-sided α = .05)

| Effect (raw *d*) | r = 0.3 | r = 0.4 | r = 0.5 | r = 0.6 | r = 0.7 |
|------------------|:-------:|:-------:|:-------:|:-------:|:-------:|
| small  (0.2)     |   277   |   238   |   199   |   159   |   120   |
| medium (0.5)     |    46   |    40   |    34   |    28   |    21   |
| large  (0.8)     |    20   |    17   |    15   |    12   |    10   |

*N* = number of subjects (each measured under both conditions).

![Required N by effect size and correlation](power_within_anova.png)

## Reproduce

```r
source("analysis/power_within_anova.R")
```

Edit the `effects`, `sd`, `rs`, `alpha`, and `target` parameters at the top of
the script for your real study. If you have pilot/literature means and SD,
replace the Cohen benchmarks with `mu = c(m1, m2)` and your `sd` directly.

## Notes / caveats

- The small/medium/large benchmarks are conventions, not your study. Use a
  defensible effect estimate (pilot, meta-analysis, or smallest effect of
  interest) for a publishable power analysis.
- `r` matters a lot here (note how N nearly halves from r=0.3 to r=0.7). If you
  have no pilot estimate for it, report the whole sensitivity range rather than
  a single number.
- If your real design gains complications (planned missingness, non-normal or
  ordinal outcome, a latent-variable/multilevel structure), the exact formula
  no longer applies — that is when a true Monte Carlo (Superpower's
  `ANOVA_power()`, or Mplus `MONTECARLO`) becomes the right tool.
