import numpy as np
import math

data = np.loadtxt(
    "/tmp/ecommerce_user_conversion.csv",
    delimiter=",",
    skiprows=1,
    dtype=np.int64,
    usecols=(1, 2, 3, 4)
)

n_users = len(data)

oct_sessions, oct_converted, nov_sessions, nov_converted = (
    data.sum(axis=0)
)

assert oct_sessions == 573981
assert oct_converted == 14075
assert nov_sessions == 637104
assert nov_converted == 17988

cr_oct = oct_converted / oct_sessions
cr_nov = nov_converted / nov_sessions

observed_difference = cr_nov - cr_oct

print("Users:", n_users)
print("October CR:", cr_oct)
print("November CR:", cr_nov)
print("Observed difference (pp):", observed_difference * 100)


patterns, counts = np.unique(
    data,
    axis=0,
    return_counts=True
)

probabilities = counts / n_users

print("Unique user patterns:", len(patterns))


rng = np.random.default_rng(42)

n_iterations = 5000

bootstrap_differences = np.empty(n_iterations)

for i in range(n_iterations):

    weights = rng.multinomial(
        n_users,
        probabilities
    )

    totals = weights @ patterns

    oct_cr = totals[1] / totals[0]
    nov_cr = totals[3] / totals[2]

    bootstrap_differences[i] = nov_cr - oct_cr


bootstrap_se = np.std(
    bootstrap_differences,
    ddof=1
)

ci_lower, ci_upper = np.quantile(
    bootstrap_differences,
    [0.025, 0.975]
)

pooled_cr = (
    oct_converted + nov_converted
) / (
    oct_sessions + nov_sessions
)

naive_se = math.sqrt(
    pooled_cr * (1 - pooled_cr)
    * (1 / oct_sessions + 1 / nov_sessions)
)

z_statistic = observed_difference / naive_se

p_value = math.erfc(
    abs(z_statistic) / math.sqrt(2)
)

print("\nBootstrap results")

print("Iterations:", n_iterations)

print(
    "Bootstrap mean difference (pp):",
    bootstrap_differences.mean() * 100
)

print("Cluster bootstrap SE (pp):", bootstrap_se * 100)

print(
    "95% bootstrap CI (pp):",
    ci_lower * 100,
    ci_upper * 100
)

print("\nNaive z-test results")

print("Naive SE (pp):", naive_se * 100)
print("Z-statistic:", z_statistic)
print("Naive p-value:", p_value)

print("SE ratio:", bootstrap_se / naive_se)



assert np.all(data >= 0)

assert np.all(data[:, 1] <= data[:, 0])
assert np.all(data[:, 3] <= data[:, 2])

assert counts.sum() == n_users

assert np.array_equal(
    counts @ patterns,
    data.sum(axis=0)
)

assert len(bootstrap_differences) == n_iterations

assert np.all(np.isfinite(bootstrap_differences))

assert ci_lower <= ci_upper

print("\nAll validation checks passed")
