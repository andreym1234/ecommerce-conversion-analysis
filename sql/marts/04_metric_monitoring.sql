begin;

drop table if exists analytics.metric_monitoring;

create table analytics.metric_monitoring as

with metrics_long as (
    select
        d.metric_date,
        extract(isodow from d.metric_date)::int as weekday,
        m.metric_name,
        m.metric_value

    from analytics.daily_metrics d

    cross join lateral (
        values
            ('dau', d.dau::numeric),
            ('purchasing_users', d.purchasing_users::numeric),

            ('user_cr',
                100.0 * d.purchasing_users
                / nullif(d.dau, 0)),

            ('session_cr',
                100.0 * d.converted_sessions
                / nullif(d.view_sessions, 0)),

            ('view_to_cart_cr',
                100.0 * d.cart_sessions
                / nullif(d.view_sessions, 0)),

            ('cart_to_purchase_cr',
                100.0 * d.funnel_sessions
                / nullif(d.cart_sessions, 0)),

            ('full_funnel_cr',
                100.0 * d.funnel_sessions
                / nullif(d.view_sessions, 0))

    ) as m(metric_name, metric_value)
),

baselines as (
    select
        *,

        count(metric_value) over moving_history
            as moving_history_days,

        avg(metric_value) over moving_history
            as moving_avg,

        stddev_samp(metric_value) over moving_history
            as moving_std,

        count(metric_value) over seasonal_history
            as seasonal_history_days,

        avg(metric_value) over seasonal_history
            as seasonal_avg,

        stddev_samp(metric_value) over seasonal_history
            as seasonal_std

    from metrics_long

    window

        moving_history as (
            partition by metric_name
            order by metric_date
            rows between 7 preceding and 1 preceding
        ),

        seasonal_history as (
            partition by metric_name, weekday
            order by metric_date
            rows between 4 preceding and 1 preceding
        )
),

scored as (
    select
        *,

        case
            when moving_history_days = 7 then
                100.0 * (metric_value - moving_avg)
                / nullif(moving_avg, 0)
        end as moving_deviation_pct,

        case
            when seasonal_history_days = 4 then
                100.0 * (metric_value - seasonal_avg)
                / nullif(seasonal_avg, 0)
        end as seasonal_deviation_pct,

        case
            when moving_history_days = 7 then
                (metric_value - moving_avg)
                / nullif(moving_std, 0)
        end as moving_z_score,

        case
            when seasonal_history_days = 4 then
                (metric_value - seasonal_avg)
                / nullif(seasonal_std, 0)
        end as seasonal_z_score

    from baselines
)

select
    *,

    case
        when metric_name = 'purchasing_users'
            then metric_value < 1000
    end as static_alert,

    moving_deviation_pct <= -20
        as moving_relative_alert,

    seasonal_deviation_pct <= -20
        as seasonal_relative_alert,

    case
        when moving_z_score is null then 'unavailable'
        when moving_z_score <= -3 then 'critical'
        when moving_z_score <= -2 then 'warning'
        else 'normal'
    end as moving_z_status,

    case
        when seasonal_z_score is null then 'unavailable'
        when seasonal_z_score <= -3 then 'critical'
        when seasonal_z_score <= -2 then 'warning'
        else 'normal'
    end as seasonal_z_status

from scored;

alter table analytics.metric_monitoring
    add primary key (metric_date, metric_name);

analyze analytics.metric_monitoring;

commit;