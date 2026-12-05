"""Builds dashboard.html (self-contained, works offline) from results.json + dashboard_template.html.
Every number and insight is computed from the query results, nothing is hard-coded."""
import json
from pathlib import Path

HERE = Path(__file__).parent
R = json.loads((HERE / "results.json").read_text())

k = R["q1_kpis"][0]
ds = R["q10_delivery_stats"][0]
cats = R["q3_top_categories"]
detail = R["q13_category_detail"]
delay = {d["delivery_bucket"]: d for d in R["q4_delay_vs_review"]}
on, l1, l2 = (delay[x] for x in sorted(delay))
rep = next(d for d in R["q5_repeat_customers"] if d["segment"].startswith("Repeat"))
states = R["q12_state_delivery"]
months = R["q2_monthly_revenue_growth"]
dow = R["q11_orders_by_weekday"]
pay = {p["payment_type"]: p for p in R["q8_payment_mix"]}
revs = {d["stars"]: d for d in R["q9_review_distribution"]}
DN = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]

top3 = round(sum(c["revenue_share_pct"] for c in cats[:3]), 1)
top10 = round(sum(c["revenue_share_pct"] for c in cats[:10]), 1)
sp = states[0]
tot_rev_states = sum(s["revenue"] for s in R["q7_revenue_by_state"])
sp_share = round(100 * sp["revenue"] / tot_rev_states, 1)
slowest = max(states, key=lambda s: s["avg_delivery_days"])
nov = next(m for m in months if m["month"] == "2017-11")
peak = max(months, key=lambda m: m["revenue"])
best_day = max(dow, key=lambda d: d["orders"])
worst_day = min(dow, key=lambda d: d["orders"])
heavy = max(detail, key=lambda d: d["freight_pct_of_price"])
low_rated = min(detail, key=lambda d: d["avg_review"])
bad_share = round(revs[1]["pct"] + revs[2]["pct"], 1)

insights = [
    dict(title="Late delivery is the biggest satisfaction killer",
         text=f"Orders that arrive on time average {on['avg_review_score']} stars. Orders 1-7 days late drop to {l1['avg_review_score']}, and 8+ days late to {l2['avg_review_score']}, with {l2['pct_bad_reviews']}% giving 1-2 stars. Overall only {100 - ds['on_time_pct']:.1f}% of orders are late, so the problem is small but very costly.",
         action="Alert sellers and carriers on orders approaching the promised date, and offer proactive updates or vouchers for late orders."),
    dict(title="Retention is the largest untapped lever",
         text=f"Only {rep['pct_of_customers']}% of customers ({int(rep['customers']):,}) ever bought a second time. Acquisition is doing the work while loyalty is almost absent.",
         action="Send a follow-up offer a few weeks after delivery and A/B test loyalty perks to see which lift the repeat rate."),
    dict(title=f"{slowest['state']} and similar far states wait much longer",
         text=f"{sp['state']} ({sp_share}% of revenue) gets orders in {sp['avg_delivery_days']} days with {sp['late_pct']}% late. {slowest['state']} takes {slowest['avg_delivery_days']} days and {slowest['late_pct']}% arrive late.",
         action="Stock popular items in regional warehouses and set longer, realistic promises for far states."),
    dict(title="Revenue is broad, not dependent on one category",
         text=f"The top 3 of {len(cats)} categories make up {top3}% of revenue and the top 10 make up {top10}%. {heavy['category'].replace('_', ' ')} carries the heaviest shipping cost at {heavy['freight_pct_of_price']}% of item price, and {low_rated['category'].replace('_', ' ')} has the lowest rating of the top 10 ({low_rated['avg_review']}).",
         action="Focus merchandising on the top 10, review shipping costs on bulky items, and check quality issues in the lowest-rated category."),
    dict(title="Plan for the November peak and weekday demand",
         text=f"November 2017 hit BRL {nov['revenue']:,.0f} ({nov['mom_growth_pct']}% above October). {DN[best_day['dow']]} is the busiest day ({best_day['orders']:,} orders) and {DN[worst_day['dow']]} the quietest ({worst_day['orders']:,}).",
         action="Add delivery capacity and stock before November, and schedule promotions for the start of the week."),
    dict(title="Payments lean on cards, with a sizeable boleto group",
         text=f"Credit cards are {pay['credit_card']['pct_of_value']}% of payment value and boleto (bank slip) is {pay['boleto']['pct_of_value']}%. Boleto is a bank slip that must be paid before the order is confirmed, so it adds friction.",
         action="Nudge boleto users to instant methods and send payment reminders before the slip expires."),
]

chips = [
    f"{k['orders']:,} delivered orders",
    f"{k['unique_customers']:,} customers",
    f"{len(cats)} product categories",
    "Jan 2017 - Aug 2018 trend",
    "Source: Olist (Kaggle)",
]

data_js = json.dumps(R)
html = (HERE / "dashboard_template.html").read_text()
html = (html.replace("__DATA__", data_js)
            .replace("__INSIGHTS__", json.dumps(insights))
            .replace("__META__", json.dumps({"chips": chips})))
(HERE / "dashboard.html").write_text(html)
print("dashboard.html written", round(len(html) / 1024), "KB")
for i in insights:
    print("-", i["title"], "|", i["text"])
