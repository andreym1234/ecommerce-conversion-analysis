with first_purchases as (
    select
        user_id,
        min(event_time) as first_purchase
    from analytics.session_events
    where event_type = 'purchase'
    group by user_id
),

segmented_sessions as (
    select
        s.*,
        p.first_purchase,
        case
            when p.first_purchase < s.session_start
                then 'prior_purchase'
            else 'no_prior_purchase'
        end as segment
    from analytics.session_mart s
    left join first_purchases p
        on s.user_id = p.user_id
    where s.has_view
),

period_sessions as (
    select
        *,
        case
            when first_view >= timestamptz '2019-10-07 00:00:00+00'
                and first_view < timestamptz '2019-10-28 00:00:00+00'
                then 'october'
            when first_view >= timestamptz '2019-11-04 00:00:00+00'
                and first_view < timestamptz '2019-11-25 00:00:00+00'
                then 'november'
        end as period
    from segmented_sessions
),

segment_metrics as (
    select
        period,
        segment,
        count(*) as view_sessions,
        count(*) filter (where converted)
            as converted_sessions
    from period_sessions
    where period is not null
    group by
        period,
        segment
),

segment_weights as (
    select
        *,
        view_sessions::numeric
            / sum(view_sessions) over (partition by period)
            as weight,
        converted_sessions::numeric
            / nullif(view_sessions, 0)
            as cr
    from segment_metrics
),

paired_segments as (
    select
        o.segment,
        o.weight as weight_oct,
        n.weight as weight_nov,
        o.cr as cr_oct,
        n.cr as cr_nov
    from segment_weights o
    join segment_weights n
        on o.segment = n.segment
    where o.period = 'october'
        and n.period = 'november'
),

decomposition as (
    select
        segment,
        weight_oct * cr_oct as contribution_oct,
        weight_nov * cr_nov as contribution_nov,

        (weight_nov - weight_oct) * cr_oct
            as mix_effect,

        weight_nov * (cr_nov - cr_oct)
            as within_effect
    from paired_segments
)

select
    coalesce(segment, 'total') as segment,

    round(sum(contribution_oct) * 100, 4)
        as contribution_oct_pp,

    round(sum(contribution_nov) * 100, 4)
        as contribution_nov_pp,

    round(sum(mix_effect) * 100, 4)
        as mix_effect_pp,

    round(sum(within_effect) * 100, 4)
        as within_effect_pp,

    round(sum(mix_effect + within_effect) * 100, 4)
        as total_effect_pp

from decomposition
group by grouping sets (
    (segment),
    ()
)
order by grouping(segment), segment;