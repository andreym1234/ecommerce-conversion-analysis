with target_sessions as (
    select
        *,
        (first_view at time zone 'UTC')::date as metric_date
    from analytics.session_mart
    where has_view
        and (first_view at time zone 'UTC')::date in (
            '2019-11-18',
            '2019-11-25'
        )
),

categorized as (
    select distinct on (
        s.user_id,
        s.user_session,
        s.session_number
    )
        s.user_id,
        s.user_session,
        s.session_number,
        s.metric_date,
        s.reached_cart,
        s.converted,
        coalesce(
            nullif(split_part(e.category_code, '.', 1), ''),
            'unknown'
        ) as category

    from target_sessions s
    left join analytics.session_events e
        on s.user_id = e.user_id
        and s.user_session = e.user_session
        and s.session_number = e.session_number
        and e.event_time = s.first_view
        and e.event_type = 'view'

    order by
        s.user_id,
        s.user_session,
        s.session_number,
        e.product_id,
        e.category_code
),

category_metrics as (
    select
        metric_date,
        category,
        count(*) as view_sessions,
        count(*) filter (where reached_cart) as cart_sessions,
        count(*) filter (where converted) as converted_sessions
    from categorized
    group by
        metric_date,
        category
)

select
    metric_date,
    category,
    view_sessions,
    cart_sessions,
    converted_sessions,

    round(
        100.0 * view_sessions
        / sum(view_sessions) over (partition by metric_date), 2
    ) as weight_pct,

    round(
        100.0 * cart_sessions
        / nullif(view_sessions, 0), 2
    ) as view_to_cart_cr,

    round(
        100.0 * converted_sessions
        / nullif(view_sessions, 0), 2
    ) as session_cr

from category_metrics
order by
    metric_date,
    view_sessions desc;




with first_views as (
    select distinct on (
        s.user_id,
        s.user_session,
        s.session_number
    )
        (s.first_view at time zone 'UTC')::date as metric_date,
        e.event_time,
        e.category_code,
        e.category_id
    from analytics.session_mart s
    left join analytics.session_events e
        on s.user_id = e.user_id
        and s.user_session = e.user_session
        and s.session_number = e.session_number
        and e.event_time = s.first_view
        and e.event_type = 'view'
    where s.has_view
        and (s.first_view at time zone 'UTC')::date in (
            '2019-11-18',
            '2019-11-25'
        )
    order by
        s.user_id,
        s.user_session,
        s.session_number,
        e.product_id,
        e.category_code,
        e.category_id
)

select
    metric_date,
    count(*) as total_sessions,

    count(*) filter (
        where event_time is null
    ) as unmatched_views,

    count(*) filter (
        where nullif(split_part(category_code, '.', 1), '') is null
    ) as missing_category_code,

    count(*) filter (
        where category_id is null
    ) as missing_category_id

from first_views
group by metric_date
order by metric_date;