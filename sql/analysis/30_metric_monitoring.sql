with baseline as (
    select
        metric_date,
        purchasing_users,

        count(purchasing_users) over (
            order by metric_date
            rows between 7 preceding and 1 preceding
        ) as history_days,

        avg(purchasing_users) over (
            order by metric_date
            rows between 7 preceding and 1 preceding
        ) as moving_avg,

        stddev_samp(purchasing_users) over (
            order by metric_date
            rows between 7 preceding and 1 preceding
        ) as moving_std

    from analytics.daily_metrics
),

scored as (
    select
        *,

        case
            when history_days = 7 then
                100.0 * (purchasing_users - moving_avg)
                / nullif(moving_avg, 0)
        end as deviation_pct,

        case
            when history_days = 7 then
                (purchasing_users - moving_avg)
                / nullif(moving_std, 0)
        end as z_score

    from baseline
)

select
    metric_date,
    purchasing_users,
    history_days,
    round(moving_avg, 2) as moving_avg,
    round(moving_std, 2) as moving_std,
    round(deviation_pct, 2) as deviation_pct,
    round(z_score, 2) as z_score,

    case
        when purchasing_users < 1000 then true
        else false
    end as static_alert,

    deviation_pct <= -20 as relative_alert,

    case
        when z_score is null then 'unavailable'
        when z_score <= -3 then 'critical'
        when z_score <= -2 then 'warning'
        else 'normal'
    end as z_status

from scored
where metric_date >= date '2019-11-18'
order by metric_date;



-- weekday seasonal monitoring

with daily as (
    select
        metric_date,
        purchasing_users,
        extract(isodow from metric_date)::int as weekday
    from analytics.daily_metrics
),

baseline as (
    select
        *,

        count(purchasing_users) over weekday_history
            as history_days,

        avg(purchasing_users) over weekday_history
            as seasonal_avg,

        stddev_samp(purchasing_users) over weekday_history
            as seasonal_std

    from daily

    window weekday_history as (
        partition by weekday
        order by metric_date
        rows between 4 preceding and 1 preceding
    )
),

scored as (
    select
        *,

        case
            when history_days = 4 then
                100.0 * (purchasing_users - seasonal_avg)
                / nullif(seasonal_avg, 0)
        end as deviation_pct,

        case
            when history_days = 4 then
                (purchasing_users - seasonal_avg)
                / nullif(seasonal_std, 0)
        end as z_score

    from baseline
)

select
    metric_date,
    weekday,
    purchasing_users,
    history_days,
    round(seasonal_avg, 2) as seasonal_avg,
    round(seasonal_std, 2) as seasonal_std,
    round(deviation_pct, 2) as deviation_pct,
    round(z_score, 2) as z_score,

    deviation_pct <= -20 as relative_alert,

    case
        when z_score is null then 'unavailable'
        when z_score <= -3 then 'critical'
        when z_score <= -2 then 'warning'
        else 'normal'
    end as z_status

from scored
where metric_date >= date '2019-11-18'
order by metric_date;