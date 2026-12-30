"""Second try. The owner has a day job: evenings only. A school wants somebody there in the daytime, so it can only be
taken with an employee. The employee is paid by the hour, and is sold by the hour."""
START = {"looked after": (8600, 415), "by the visit": (6700, -1485)}
SAWMILL, SCHOOL, SMALL, HOUR = 2400, 5200, 1300, 450
COST = 175                      # an hour with fees and holiday pay, first guess
def play(contract, sawmill, small, hire_at, school, own=6, paid=40, sold=10, months=12, dismiss=0):
    money, base = START[contract]; low = money; last = 0
    for m in range(1, months + 1):
        here = hire_at and m >= hire_at and not (dismiss and m >= dismiss)
        last = base + own * HOUR + (SAWMILL if sawmill else 0) + (SMALL * min(2, max(0, m - 1)) if small else 0)
        if here: last += sold * HOUR - paid * COST + (SCHOOL if school else 0)
        money += last; low = min(low, money)
    return last, low, money
print("%-13s %-38s %8s %8s %8s" % ("clinic", "way", "month", "lowest", "after 12"))
W = [("alone, all evening customers", 1, 1, 0, 0, 6, 40, 10, 0), ("employee and school", 1, 1, 3, 1, 6, 40, 10, 0),
     ("employee, school, few hours sold", 1, 1, 3, 1, 6, 40, 3, 0), ("employee, no school", 1, 1, 3, 0, 6, 40, 10, 0),
     ("said no to nearly all, hired anyway", 0, 0, 1, 0, 3, 40, 3, 0), ("the same, stops after 3 months", 0, 0, 1, 0, 3, 40, 3, 4),
     ("nobody, no hire", 0, 0, 0, 0, 3, 40, 0, 0), ("employee and school, 60 h", 1, 1, 3, 1, 6, 60, 22, 0)]
for c in START:
    for name, *a in W:
        print("%-13s %-38s %8d %8d %8d" % ((c, name) + play(c, a[0], a[1], a[2], a[3], a[4], a[5], a[6], 12, a[7])))
