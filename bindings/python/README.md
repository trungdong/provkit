# provkit for Python

Checks a [W3C PROV](https://www.w3.org/TR/prov-overview/) record against
[PROV-CONSTRAINTS](https://www.w3.org/TR/2013/REC-prov-constraints-20130430/)
and says which statements break which rule. Not published yet.

```python
import provkit

report = provkit.validate(text)          # PROV-JSON or PROV-N
report = provkit.validate(document)      # a prov.model.ProvDocument

report.is_valid
print(report)                            # the explanation, for people
report.to_json()                         # and for programs
for failure in report.failures:
    failure.rule                         # 42
    failure.message
    failure.statements                   # what to look at
    failure.chain                        # how they lead to the failure
```

`ValueError` says where text stops being PROV. One wheel serves CPython 3.10
and later. The package does not depend on `prov`.

To build and test in a virtual environment, with the corpus submodule
checked out:

```sh
cargo build --release -p provkit-cli     # in the repository's root
cd bindings/python
pip install maturin pytest prov
maturin develop --release
pytest
```
