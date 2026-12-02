with daily_comparison as (
    select
        metric_date,
        extract(isodow from metric_date) as weekday,
        dau,
        purchasing_users,
        user_cr,

        lag(purchasing_users, 1)
            over (order by metric_date) as purchasers_prev_day,

        lag(purchasing_users, 7)
            over (order by metric_date) as purchasers_prev_week,

        lag(user_cr, 7)
            over (order by metric_date) as user_cr_prev_week

    from analytics.daily_metrics
)

select
    metric_date,
    weekday,
    dau,
    purchasing_users,
    user_cr,

    round(
        100.0 * (purchasing_users - purchasers_prev_day)
        / nullif(purchasers_prev_day, 0), 2
    ) as purchasers_dod_pct,

    round(
        100.0 * (purchasing_users - purchasers_prev_week)
        / nullif(purchasers_prev_week, 0), 2
    ) as purchasers_wow_pct,

    user_cr - user_cr_prev_week as user_cr_wow_pp

from daily_comparison
where metric_date between '2019-11-18' and '2019-11-30'
order by metric_date;



-- purchasing users decomposition

with daily as (
    select
        metric_date,
        dau,
        purchasing_users,
        purchasing_users::numeric
            / nullif(dau, 0) as cr
    from analytics.daily_metrics
),

comparison as (
    select
        *,
        lag(dau) over (order by metric_date)
            as prev_dau,
        lag(cr) over (order by metric_date)
            as prev_cr,
        lag(purchasing_users) over (order by metric_date)
            as prev_purchasing_users
    from daily
),

decomposition as (
    select
        metric_date,
        purchasing_users - prev_purchasing_users
            as total_change,
        (dau - prev_dau) * prev_cr
            as volume_effect,
        dau * (cr - prev_cr)
            as conversion_effect
    from comparison
)

select
    metric_date,
    total_change,
    round(volume_effect, 2) as volume_effect,
    round(conversion_effect, 2) as conversion_effect,
    round(volume_effect + conversion_effect, 2)
        as calculated_change
from decomposition
where metric_date between '2019-11-18' and '2019-11-30'
order by metric_date;



-- funnel diagnosis

select
    metric_date,
    view_sessions,
    cart_sessions,
    funnel_sessions,
    converted_sessions,
    view_to_cart_cr,
    cart_to_purchase_cr,
    full_funnel_cr,
    session_cr
from analytics.daily_metrics
where metric_date between '2019-11-18' and '2019-11-30'
order by metric_date;



-- funnel conversion decomposition

with daily_funnel as (
    select
        metric_date,
        cart_sessions::numeric
            / nullif(view_sessions, 0) as cart_cr,
        funnel_sessions::numeric
            / nullif(cart_sessions, 0) as purchase_cr
    from analytics.daily_metrics
),

comparison as (
    select
        *,
        lag(cart_cr) over (order by metric_date)
            as prev_cart_cr,
        lag(purchase_cr) over (order by metric_date)
            as prev_purchase_cr
    from daily_funnel
),

decomposition as (
    select
        metric_date,

        cart_cr * purchase_cr
            - prev_cart_cr * prev_purchase_cr
            as total_change,

        (cart_cr - prev_cart_cr) * prev_purchase_cr
            as cart_effect,

        cart_cr * (purchase_cr - prev_purchase_cr)
            as purchase_effect

    from comparison
)

select
    metric_date,
    round(total_change * 100, 4) as total_change_pp,
    round(cart_effect * 100, 4) as cart_effect_pp,
    round(purchase_effect * 100, 4) as purchase_effect_pp,
    round((cart_effect + purchase_effect) * 100, 4)
        as calculated_change_pp
from decomposition
where metric_date between '2019-11-18' and '2019-11-30'
order by metric_date;



-- event quality diagnosis

select
    (event_time at time zone 'UTC')::date as metric_date,
    event_type,
    count(*) as events,
    count(distinct user_id) as users,
    count(distinct extract(
        hour from event_time at time zone 'UTC'
    )) as active_hours
from analytics.session_events
where (event_time at time zone 'UTC')::date in (
    '2019-11-18',
    '2019-11-24',
    '2019-11-25'
)
group by
    metric_date,
    event_type
order by
    metric_date,
    event_type;



-- user segment diagnosis

with first_purchases as (
    select
        user_id,
        min(event_time) as first_purchase
    from analytics.session_events
    where event_type = 'purchase'
    group by user_id
),

user_daily as (
    select
        (event_time at time zone 'UTC')::date as metric_date,
        user_id,
        bool_or(event_type = 'purchase') as purchased
    from analytics.session_events
    where (event_time at time zone 'UTC')::date in (
        '2019-11-18',
        '2019-11-24',
        '2019-11-25'
    )
    group by
        metric_date,
        user_id
),

segmented as (
    select
        u.*,
        case
            when p.first_purchase <
                (u.metric_date::timestamp at time zone 'UTC')
                then 'prior_purchase'
            else 'no_prior_purchase'
        end as segment
    from user_daily u
    left join first_purchases p
        on u.user_id = p.user_id
)

select
    metric_date,
    segment,
    count(*) as active_users,
    count(*) filter (where purchased) as purchasing_users,

    round(
        100.0 * count(*)
        / sum(count(*)) over (partition by metric_date), 2
    ) as weight_pct,

    round(
        100.0 * count(*) filter (where purchased)
        / nullif(count(*), 0), 2
    ) as user_cr

from segmented
group by
    metric_date,
    segment
order by
    metric_date,
    segment;