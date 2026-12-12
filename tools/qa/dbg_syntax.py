def f(a, b=None, c=None):
    return (a, b, c)


print(
    f(
        "POST",
        body={"x": 1},
        c=2,
    )
)
