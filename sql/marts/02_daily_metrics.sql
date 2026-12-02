begin;

drop table if exists analytics.daily_metrics;

create table analytics.daily_metrics as

with calendar as (
    select
        date '2019-10-01' + i as metric_date
    from generate_series(
        0,
        date '2019-11-30' - date '2019-10-01'
    ) as g(i)
),

user_daily as (
    select
        (event_time at time zone 'UTC')::date as metric_date,
        user_id,
        bool_or(event_type = 'purchase') as purchased,
        count(distinct (user_session, session_number))
            as active_sessions
    from analytics.session_events
    group by
        metric_date,
        user_id
),

daily_activity as (
    select
        metric_date,
        count(*) as dau,
        count(*) filter (where purchased) as purchasing_users,
        sum(active_sessions) as active_sessions
    from user_daily
    group by metric_date
),

rolling_activity as (
    select
        c.metric_date,
        count(distinct u.user_id) as rolling_wau
    from calendar c
    join user_daily u
        on u.metric_date between c.metric_date - 6
        and c.metric_date
    group by c.metric_date
    having count(distinct u.metric_date) = 7
),

daily_sessions as (
    select
        session_date as metric_date,
        count(*) as sessions_started
    from analytics.session_mart
    group by session_date
),

daily_funnel as (
    select
        (first_view at time zone 'UTC')::date as metric_date,
        count(*) as view_sessions,
        count(*) filter (where converted) as converted_sessions,
        count(*) filter (where reached_cart) as cart_sessions,
        count(*) filter (where completed_funnel) as funnel_sessions
    from analytics.session_mart
    where has_view
    group by metric_date
)

select
    c.metric_date,
    a.dau,
    r.rolling_wau,

    round(
        100.0 * a.dau / nullif(r.rolling_wau, 0), 2
    ) as stickiness,

    a.purchasing_users,

    round(
        100.0 * a.purchasing_users / nullif(a.dau, 0), 2
    ) as user_cr,

    a.active_sessions,
    s.sessions_started,

    round(
        a.active_sessions::numeric / nullif(a.dau, 0), 2
    ) as sessions_per_user,

    f.view_sessions,
    f.converted_sessions,
    f.cart_sessions,
    f.funnel_sessions,

    round(
        100.0 * f.converted_sessions
        / nullif(f.view_sessions, 0), 2
    ) as session_cr,

    round(
        100.0 * f.cart_sessions
        / nullif(f.view_sessions, 0), 2
    ) as view_to_cart_cr,

    round(
        100.0 * f.funnel_sessions
        / nullif(f.cart_sessions, 0), 2
    ) as cart_to_purchase_cr,

    round(
        100.0 * f.funnel_sessions
        / nullif(f.view_sessions, 0), 2
    ) as full_funnel_cr

from calendar c
left join daily_activity a using (metric_date)
left join rolling_activity r using (metric_date)
left join daily_sessions s using (metric_date)
left join daily_funnel f using (metric_date);

alter table analytics.daily_metrics
    add primary key (metric_date);

analyze analytics.daily_metrics;

commit;