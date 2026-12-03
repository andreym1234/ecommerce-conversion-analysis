copy (
    with period_sessions as (
        select
            user_id,
            converted::int as conversion,

            case
                when (first_view at time zone 'UTC')::date
                    between '2019-10-07' and '2019-10-27'
                    then 'october'

                when (first_view at time zone 'UTC')::date
                    between '2019-11-04' and '2019-11-24'
                    then 'november'
            end as period

        from analytics.session_mart
        where has_view
    )

    select
        user_id,

        count(*) filter (
            where period = 'october'
        ) as oct_sessions,

        count(*) filter (
            where period = 'october'
                and conversion = 1
        ) as oct_converted,

        count(*) filter (
            where period = 'november'
        ) as nov_sessions,

        count(*) filter (
            where period = 'november'
                and conversion = 1
        ) as nov_converted

    from period_sessions
    where period is not null
    group by user_id
    order by user_id

) to stdout with (
    format csv,
    header true
);