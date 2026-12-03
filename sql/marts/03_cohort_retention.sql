begin;

drop table if exists analytics.cohort_retention;

create table analytics.cohort_retention as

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

last_activity as (
    select
        cohort_date,
        user_id,
        max(day_number) as last_active_day,
        max(day_number) filter (
            where day_number <= 14
        ) as last_active_day_14
    from cohort_activity
    group by
        cohort_date,
        user_id
),

cohort_grid as (
    select
        c.cohort_date,
        c.cohort_size,
        g.day_number
    from cohort_sizes c
    cross join generate_series(0, 14) as g(day_number)
),

rolling_counts as (
    select
        g.cohort_date,
        g.day_number,

        count(l.user_id) filter (
            where l.last_active_day >= g.day_number
        ) as rolling_users,

        count(l.user_id) filter (
            where l.last_active_day_14 >= g.day_number
        ) as rolling_users_14

    from cohort_grid g
    left join last_activity l
        on g.cohort_date = l.cohort_date
    group by
        g.cohort_date,
        g.day_number
),

retention as (
    select
        g.*,

        case
            when g.cohort_date + g.day_number
                <= date '2019-11-30'
            then coalesce(r.returned_users, 0)
        end as returned_users,

        case
            when g.cohort_date + g.day_number
                <= date '2019-11-30'
            then coalesce(rc.rolling_users, 0)
        end as rolling_users,

        case
            when g.cohort_date + 14
                <= date '2019-11-30'
            then coalesce(rc.rolling_users_14, 0)
        end as rolling_users_14

    from cohort_grid g
    left join retention_counts r
        on g.cohort_date = r.cohort_date
        and g.day_number = r.day_number
    left join rolling_counts rc
        on g.cohort_date = rc.cohort_date
        and g.day_number = rc.day_number
)

select
    *,
    round(
        100.0 * returned_users
        / nullif(cohort_size, 0), 2
    ) as retention_pct,

    round(
        100.0 * rolling_users
        / nullif(cohort_size, 0), 2
    ) as rolling_retention_pct,

    round(
        100.0 * rolling_users_14
        / nullif(cohort_size, 0), 2
    ) as rolling_retention_14_pct

from retention;

alter table analytics.cohort_retention
    add primary key (cohort_date, day_number);

analyze analytics.cohort_retention;

commit;