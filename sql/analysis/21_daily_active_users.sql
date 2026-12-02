select
    (event_time at time zone 'UTC')::date as activity_date,
    count(distinct user_id) as dau
from analytics.session_events
group by activity_date
order by activity_date;