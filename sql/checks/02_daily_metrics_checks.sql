-- 1. calendar coverage check

select
    count(*) as total_days,
    min(metric_date) as first_date,
    max(metric_date) as last_date,
    count(distinct metric_date) as unique_dates
from analytics.daily_metrics;


-- 2. missing data check

select
    count(*) filter (where dau is null) as missing_dau,
    count(*) filter (where rolling_wau is null) as missing_wau,
    count(*) filter (where purchasing_users is null)
        as missing_purchasers,
    count(*) filter (where view_sessions is null)
        as missing_funnel
from analytics.daily_metrics;


-- 3. business logic checks

select
    count(*) filter (
        where purchasing_users > dau
    ) as invalid_purchasers,

    count(*) filter (
        where dau > rolling_wau
    ) as invalid_wau,

    count(*) filter (
        where active_sessions < sessions_started
    ) as invalid_sessions,

    count(*) filter (
        where converted_sessions > view_sessions
    ) as invalid_conversion,

    count(*) filter (
        where cart_sessions > view_sessions
    ) as invalid_cart,

    count(*) filter (
        where funnel_sessions > cart_sessions
            or funnel_sessions > converted_sessions
    ) as invalid_funnel

from analytics.daily_metrics;


-- 4. metric range checks

select
    count(*) filter (
        where user_cr not between 0 and 100
    ) as invalid_user_cr,

    count(*) filter (
        where session_cr not between 0 and 100
    ) as invalid_session_cr,

    count(*) filter (
        where stickiness not between 0 and 100
    ) as invalid_stickiness,

    count(*) filter (
        where full_funnel_cr not between 0 and 100
    ) as invalid_full_funnel_cr

from analytics.daily_metrics;


-- 5. session mart reconciliation

select
    sum(sessions_started) as total_sessions,
    sum(view_sessions) as view_sessions,
    sum(converted_sessions) as converted_sessions,
    sum(cart_sessions) as cart_sessions,
    sum(funnel_sessions) as funnel_sessions
from analytics.daily_metrics;


-- 6. rolling wau reconciliation

select
    metric_date,
    rolling_wau
from analytics.daily_metrics
where extract(isodow from metric_date) = 7
order by metric_date;