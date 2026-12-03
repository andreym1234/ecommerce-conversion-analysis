with period_sessions as (
    select
        user_id,
        converted::int as conversion,

        case
            when (first_view at time zone 'UTC')::date
                between '2019-10-07' and '2019-10-27'
                then 'october'

            when (first_view at time zone 'UTC')::date
                between '2019-11-04' and '2019-11-24'
                then 'november'
        end as period

    from analytics.session_mart
    where has_view
)

select
    period,
    count(*) as view_sessions,
    count(distinct user_id) as users,
    sum(conversion) as converted_sessions,

    round(avg(conversion), 6) as mean_conversion,

    round(var_pop(conversion), 6) as population_variance,
    round(var_samp(conversion), 6) as sample_variance,

    round(stddev_pop(conversion), 6) as population_std,
    round(stddev_samp(conversion), 6) as sample_std

from period_sessions
where period is not null
group by period
order by period desc;



-- standard error of session conversion

with period_sessions as (
    select
        user_id,
        converted::int as conversion,

        case
            when (first_view at time zone 'UTC')::date
                between '2019-10-07' and '2019-10-27'
                then 'october'

            when (first_view at time zone 'UTC')::date
                between '2019-11-04' and '2019-11-24'
                then 'november'
        end as period

    from analytics.session_mart
    where has_view
),

period_statistics as (
    select
        period,
        count(*) as n,
        count(distinct user_id) as users,
        avg(conversion) as mean_conversion,
        stddev_samp(conversion) as sample_std
    from period_sessions
    where period is not null
    group by period
)

select
    period,
    n,
    users,
    round(mean_conversion, 6) as mean_conversion,
    round(sample_std, 6) as sample_std,

    round(
        sample_std / sqrt(n::numeric), 8
    ) as standard_error,

    round(
        sqrt(
            mean_conversion * (1 - mean_conversion)
            / n
        ), 8
    ) as bernoulli_se

from period_statistics
order by period desc;



-- confidence intervals for session conversion

with period_sessions as (
    select
        converted::int as conversion,

        case
            when (first_view at time zone 'UTC')::date
                between '2019-10-07' and '2019-10-27'
                then 'october'

            when (first_view at time zone 'UTC')::date
                between '2019-11-04' and '2019-11-24'
                then 'november'
        end as period

    from analytics.session_mart
    where has_view
),

period_statistics as (
    select
        period,
        count(*) as n,
        avg(conversion) as cr
    from period_sessions
    where period is not null
    group by period
),

standard_errors as (
    select
        *,
        sqrt(cr * (1 - cr) / n) as se
    from period_statistics
)

select
    period,
    n,
    round(cr * 100, 4) as conversion_pct,
    round(se * 100, 4) as se_pp,

    round(
        (cr - 1.96 * se) * 100, 4
    ) as ci_lower_pct,

    round(
        (cr + 1.96 * se) * 100, 4
    ) as ci_upper_pct

from standard_errors
order by period desc;



-- two-proportion z-test

with period_sessions as (
    select
        converted::int as conversion,

        case
            when (first_view at time zone 'UTC')::date
                between '2019-10-07' and '2019-10-27'
                then 'october'

            when (first_view at time zone 'UTC')::date
                between '2019-11-04' and '2019-11-24'
                then 'november'
        end as period

    from analytics.session_mart
    where has_view
),

period_statistics as (
    select
        period,
        count(*) as n,
        sum(conversion) as x,
        avg(conversion) as cr
    from period_sessions
    where period is not null
    group by period
),

paired as (
    select
        a.n as n_oct,
        b.n as n_nov,
        a.cr as cr_oct,
        b.cr as cr_nov,

        (a.x + b.x)::numeric
            / (a.n + b.n) as pooled_cr

    from period_statistics a
    cross join period_statistics b
    where a.period = 'october'
        and b.period = 'november'
),

test_statistics as (
    select
        *,
        sqrt(
            pooled_cr * (1 - pooled_cr)
            * (1.0 / n_oct + 1.0 / n_nov)
        ) as pooled_se
    from paired
)

select
    round(cr_oct * 100, 4) as oct_cr_pct,
    round(cr_nov * 100, 4) as nov_cr_pct,

    round(
        (cr_nov - cr_oct) * 100, 4
    ) as difference_pp,

    round(pooled_cr, 8) as pooled_cr,
    round(pooled_se, 8) as pooled_se,

    round(
        (cr_nov - cr_oct) / pooled_se, 4
    ) as z_statistic

from test_statistics;