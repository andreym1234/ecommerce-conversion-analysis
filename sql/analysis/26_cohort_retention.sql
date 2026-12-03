with user_daily as (
    select distinct
        user_id,
        (event_time at time zone 'UTC')::date as activity_date
    from analytics.session_events
),

user_cohorts as (
    select
        user_id,
        min(activity_date) as cohort_date
    from user_daily
    group by user_id
),

cohort_sizes as (
    select
        cohort_date,
        count(*) as cohort_size
    from user_cohorts
    group by cohort_date
),

cohort_activity as (
    select
        c.cohort_date,
        u.user_id,
        u.activity_date - c.cohort_date as day_number
    from user_daily u
    join user_cohorts c
        on u.user_id = c.user_id
),

retention_counts as (
    select
        cohort_date,
        day_number,
        count(*) as returned_users
    from cohort_activity
    where day_number between 0 and 14
    group by
        cohort_date,
        day_number
),

cohort_grid as (
    select
        c.cohort_date,
        c.cohort_size,
        g.day_number
    from cohort_sizes c
    cross join generate_series(0, 14) as g(day_number)
),

retention as (
    select
        g.*,
        case
            when g.cohort_date + g.day_number > date '2019-11-30'
                then null
            else coalesce(r.returned_users, 0)
        end as returned_users
    from cohort_grid g
    left join retention_counts r
        on g.cohort_date = r.cohort_date
        and g.day_number = r.day_number
)

select
    cohort_date,
    cohort_size,
    day_number,
    returned_users,
    round(
        100.0 * returned_users / nullif(cohort_size, 0), 2
    ) as retention_pct
from retention
where day_number in (0, 1, 7, 14)
    and cohort_date in (
        '2019-10-01',
        '2019-10-02',
        '2019-11-16',
        '2019-11-28'
    )
order by
    cohort_date,
    day_number;



-- classic retention cohort matrix

select
    cohort_date,
    max(cohort_size) as cohort_size,

    max(retention_pct) filter (
        where day_number = 0
    ) as d0,

    max(retention_pct) filter (
        where day_number = 1
    ) as d1,

    max(retention_pct) filter (
        where day_number = 3
    ) as d3,

    max(retention_pct) filter (
        where day_number = 7
    ) as d7,

    max(retention_pct) filter (
        where day_number = 14
    ) as d14

from analytics.cohort_retention
group by cohort_date
order by cohort_date;



-- weighted retention

select
    day_number,
    count(*) as cohorts_count,
    sum(cohort_size) as total_users,
    sum(returned_users) as returned_users,

    round(
        100.0 * sum(returned_users)
        / nullif(sum(cohort_size), 0), 2
    ) as weighted_retention_pct,

    round(
        100.0 * sum(rolling_users_14)
        / nullif(sum(cohort_size), 0), 2
    ) as weighted_rolling_14_pct

from analytics.cohort_retention
where cohort_date + 14 <= date '2019-11-30'
    and day_number in (0, 1, 3, 7, 14)
group by day_number
order by day_number;