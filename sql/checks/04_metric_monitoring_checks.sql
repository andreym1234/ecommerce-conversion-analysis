select
    count(*) as total_rows,
    count(distinct metric_date) as total_dates,
    count(distinct metric_name) as total_metrics
from analytics.metric_monitoring;


select
    metric_date,
    metric_name,
    count(*)
from analytics.metric_monitoring
group by metric_date, metric_name
having count(*) > 1;


select
    metric_name,

    count(*) filter (
        where moving_history_days = 7
    ) as moving_available,

    count(*) filter (
        where seasonal_history_days = 4
    ) as seasonal_available

from analytics.metric_monitoring
group by metric_name
order by metric_name;



select
    count(*) filter (
        where moving_history_days < 7
            and (
                moving_deviation_pct is not null
                or moving_z_score is not null
            )
    ) as invalid_moving_scores,

    count(*) filter (
        where seasonal_history_days < 4
            and (
                seasonal_deviation_pct is not null
                or seasonal_z_score is not null
            )
    ) as invalid_seasonal_scores

from analytics.metric_monitoring;




with reference_baselines as (
    select
        m.metric_date,
        m.metric_name,

        avg(h.metric_value) filter (
            where h.metric_date >= m.metric_date - 7
        ) as expected_moving_avg,

        avg(h.metric_value) filter (
            where h.weekday = m.weekday
        ) as expected_seasonal_avg

    from analytics.metric_monitoring m

    left join analytics.metric_monitoring h
        on m.metric_name = h.metric_name
        and h.metric_date >= m.metric_date - 28
        and h.metric_date < m.metric_date

    group by
        m.metric_date,
        m.metric_name
)

select
    count(*) filter (
        where m.moving_avg is distinct from r.expected_moving_avg
    ) as invalid_moving_baseline,

    count(*) filter (
        where m.seasonal_avg is distinct from r.expected_seasonal_avg
    ) as invalid_seasonal_baseline

from analytics.metric_monitoring m

join reference_baselines r
    using (metric_date, metric_name);



select
    count(*) filter (
        where moving_z_status is distinct from
            case
                when moving_z_score is null then 'unavailable'
                when moving_z_score <= -3 then 'critical'
                when moving_z_score <= -2 then 'warning'
                else 'normal'
            end
    ) as invalid_moving_status,

    count(*) filter (
        where seasonal_z_status is distinct from
            case
                when seasonal_z_score is null then 'unavailable'
                when seasonal_z_score <= -3 then 'critical'
                when seasonal_z_score <= -2 then 'warning'
                else 'normal'
            end
    ) as invalid_seasonal_status

from analytics.metric_monitoring;




