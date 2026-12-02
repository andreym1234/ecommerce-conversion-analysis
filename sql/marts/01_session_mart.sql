begin;

drop table if exists analytics.session_mart;

create table analytics.session_mart as

with first_carts as (
    select
        s.user_id,
        s.user_session,
        s.session_number,
        min(e.event_time) as first_cart_after_view
    from analytics.sessions s
    join analytics.session_events e
        on s.user_id = e.user_id
        and s.user_session = e.user_session
        and s.session_number = e.session_number
    where e.event_type = 'cart'
        and e.event_time > s.first_view
    group by
        s.user_id,
        s.user_session,
        s.session_number
)
select
    s.*,
    (s.session_start at time zone 'UTC')::date as session_date,
    extract(epoch from (s.session_end - s.session_start))
        as session_duration_sec,
    c.first_cart_after_view,
    s.first_view is not null as has_view,
    s.last_purchase is not null as has_purchase,
    coalesce(s.last_purchase > s.first_view, false)
        as converted,
    c.first_cart_after_view is not null as reached_cart,
    coalesce(s.last_purchase > c.first_cart_after_view, false)
        as completed_funnel
from analytics.sessions s
left join first_carts c
    on s.user_id = c.user_id
    and s.user_session = c.user_session
    and s.session_number = c.session_number;

alter table analytics.session_mart
    add primary key (user_id, user_session, session_number);

create index idx_session_mart_date
    on analytics.session_mart (session_date);

create index idx_session_mart_first_view
    on analytics.session_mart (first_view);

analyze analytics.session_mart;

commit;
