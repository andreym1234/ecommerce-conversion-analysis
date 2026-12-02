select
    date_trunc(
        'week',
        event_time at time zone 'UTC'
    )::date as week_start,
    count(distinct user_id) as wau
from analytics.session_events
group by week_start
order by week_start;