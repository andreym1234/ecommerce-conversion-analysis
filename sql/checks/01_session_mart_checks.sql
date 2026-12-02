-- 1. row count check

select
    (select count(*) from analytics.sessions) as source_rows,
    (select count(*) from analytics.session_mart) as mart_rows;


-- 2. primary key uniqueness check

select
    user_id,
    user_session,
    session_number,
    count(*)
from analytics.session_mart
group by
    user_id,
    user_session,
    session_number
having count(*) > 1;


-- 3. business logic checks

select
    count(*) filter (
        where completed_funnel and not converted
    ) as invalid_funnel,

    count(*) filter (
        where completed_funnel and not reached_cart
    ) as invalid_cart,

    count(*) filter (
        where converted and not has_view
    ) as invalid_view,

    count(*) filter (
        where converted and not has_purchase
    ) as invalid_purchase,

    count(*) filter (
        where session_duration_sec < 0
    ) as invalid_duration

from analytics.session_mart;


-- 4. session statistics

select
    count(*) as total_sessions,
    count(*) filter (where has_view) as view_sessions,
    count(*) filter (where has_purchase) as purchase_sessions,
    count(*) filter (where converted) as converted_sessions,
    count(*) filter (where reached_cart) as cart_sessions,
    count(*) filter (where completed_funnel) as funnel_sessions
from analytics.session_mart;


-- 5. conversion and funnel regression check

with segmented as (
    select
        *,
        case
            when first_view >= timestamptz '2019-10-07 00:00:00+00'
                and first_view < timestamptz '2019-10-28 00:00:00+00'
                then 'October'
            when first_view >= timestamptz '2019-11-04 00:00:00+00'
                and first_view < timestamptz '2019-11-25 00:00:00+00'
                then 'November'
        end as month
    from analytics.session_mart
    where has_view
)
select
    month,
    count(*) as view_sessions,
    count(*) filter (where converted) as converted_sessions,
    count(*) filter (where reached_cart) as cart_sessions,
    count(*) filter (where completed_funnel) as funnel_sessions,

    round(
        100.0 * count(*) filter (where converted)
        / nullif(count(*), 0), 2
    ) as session_cr,

    round(
        100.0 * count(*) filter (where reached_cart)
        / nullif(count(*), 0), 2
    ) as view_to_cart_cr,

    round(
        100.0 * count(*) filter (where completed_funnel)
        / nullif(count(*) filter (where reached_cart), 0), 2
    ) as cart_to_purchase_cr,

    round(
        100.0 * count(*) filter (where completed_funnel)
        / nullif(count(*), 0), 2
    ) as full_funnel_cr

from segmented
where month is not null
group by month
order by month;