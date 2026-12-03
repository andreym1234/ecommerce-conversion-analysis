with purchase_history as (
    select
        user_id,

        count(*) as purchase_events,

        count(distinct (user_session, session_number))
            as purchase_sessions,

        count(distinct (
            event_time at time zone 'UTC'
        )::date) as purchase_days,

        min(event_time) as first_purchase,
        max(event_time) as last_purchase

    from analytics.session_events
    where event_type = 'purchase'
    group by user_id
)

select
    count(*) as purchasing_users,

    count(*) filter (
        where purchase_sessions >= 2
    ) as repeat_session_buyers,

    count(*) filter (
        where purchase_days >= 2
    ) as repeat_day_buyers,

    round(
        100.0 * count(*) filter (
            where purchase_sessions >= 2
        ) / nullif(count(*), 0), 2
    ) as session_rpr,

    round(
        100.0 * count(*) filter (
            where purchase_days >= 2
        ) / nullif(count(*), 0), 2
    ) as day_rpr

from purchase_history;



-- 14-day repeat purchase rate

with purchase_days as (
    select distinct
        user_id,
        (event_time at time zone 'UTC')::date as purchase_date
    from analytics.session_events
    where event_type = 'purchase'
),

numbered_purchases as (
    select
        user_id,
        purchase_date,
        row_number() over (
            partition by user_id
            order by purchase_date
        ) as purchase_number
    from purchase_days
),

purchase_history as (
    select
        user_id,

        min(purchase_date) filter (
            where purchase_number = 1
        ) as first_purchase_date,

        min(purchase_date) filter (
            where purchase_number = 2
        ) as second_purchase_date

    from numbered_purchases
    group by user_id
),

eligible_buyers as (
    select
        *,
        second_purchase_date - first_purchase_date
            as days_to_repeat
    from purchase_history
    where first_purchase_date + 14 <= date '2019-11-30'
)

select
    count(*) as eligible_buyers,

    count(*) filter (
        where days_to_repeat between 1 and 14
    ) as repeat_buyers,

    round(
        100.0 * count(*) filter (
            where days_to_repeat between 1 and 14
        ) / nullif(count(*), 0), 2
    ) as rpr_14_pct

from eligible_buyers;