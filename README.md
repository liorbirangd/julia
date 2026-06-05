# Multiple Inheritance Prototype — `inheritance-v2.0`

Adds multiple inheritance to Julia's nominal type system. Single-supertype
behavior is unchanged, reuses the existing
dispatch infrastructure.

## 1. Idea

Each type gets an ordered list of *N* direct supertypes, with:

1. Single-super types behave the same as on `master`.
2. **C3 linearisation** gives every type one well-defined MRO
   `[T, ..., Any]`.
3. Dispatch picks the method whose parameter is earliest in the query's
   MRO, simultaneously for every MI-typed argument.

Syntax:

```julia
struct C <: A, B end
abstract type A <: T1, T2 end
```

Single-super syntax is unchanged.

## 2. API

| API | Description |
|-----|-------------|
| `struct A <: B, C end` | Ordered multi-super declaration. |
| `T.supers` | `Core.SimpleVector` of direct supertypes. |
| `Base.supertype(T)` | Full svec. **Changed** (was a single `DataType`). |
| `Base.supertype(T, i)` | *i*-th direct super. |
| `Base.mro(T)` / `Base.mro(T, i)` | C3 linearisation; throws on unlinearisable. |

Internal C (`src/julia_internal.h`): `jl_get_datatype_mro`,
`jl_find_ancestor`.

## 3. Tests

- `test/mi.jl` (140 lines, default run, `make test-mi`).
- `test/experiments_dispatch_behavior.jl` (standalone) — SI vs
  MI vs MI with flipped supers order.
- `test/experiments_extensibility.jl` (standalone) — SI/MI ×
  SD/MD across four scenarios and refactoring case.

## 4. Setting up, building, and running

### WSL2 setup (Windows only)

If you already have a Linux environment, skip to *Build dependencies*.
From Windows PowerShell:

```powershell
wsl --install -d Ubuntu
```

### Build dependencies (WSL / native Linux)

On Debian/Ubuntu:

```sh
sudo apt-get update
sudo apt-get install build-essential libatomic1 python3 gfortran \
  perl wget m4 cmake pkg-config curl git
```

### Clone and check out this branch

```sh
git clone https://github.com/liorbirangd/julia.git
cd julia
git checkout inheritance-v2.0
```

### Build

```sh
make -j$(nproc)    # full build, ~10 min from clean; incremental after
make clean         # if package loading errors out, this clears packages,
                   # which will be rebuild later
```

### Run the suites

```sh
make test-core                            # full regression, ~10–15 min
make test-mi                              # MI tests, ~30s
./usr/bin/julia test/experiments_*.jl     # standalone experiments
```

### Visula Studio (optional)

- Install the **WSL** and **Julia** extensions in VS.
- Point the Julia extension to your custom build:
  `/home/<user>/julia/usr/bin/julia`.

Daily entry from Windows PowerShell:

```powershell
wsl -d Ubuntu
```

```sh
cd ~/julia
code .              # opens VS Code attached to WSL
```

## 5. Architecture

Per-function breakdown in `mi_changes.csv` (88 rows).

**A. Representation.** `jl_datatype_t.supers` is now `jl_svec_t*` (was
`jl_datatype_t*`). Single-super constructors wrap with `jl_svec1`.
Staticdata serialisation drops its old special case for super.

**B. Parsing.** flisp parser, JuliaSyntax, lowerer, deparser, and
`_setsuper!` accept `struct A <: B, C, ... end`, lowering to
`(call (core _setsuper!) name (call (core svec) ,@supers))`.

**C. Bootstrap.** Every supers assignment in `jl_init_types`,
`post_boot_hooks`, `jl_resolve_typegroup`, `inst_datatype_inner`, and
`jl_reinstantiate_inner_types` writes an svec; resolution and the
inline-alloc reachability check run over every super.

**D. Chain walks.** Two C primitives replace every manual
`while (xd != jl_any_type) xd = xd->supers`:

- `jl_get_datatype_mro(dt)` — fresh C3 svec `[dt, ..., Any]`; errors if
  unlinearisable. No cache.
- `jl_find_ancestor(dt, query)` — first MRO entry matching `query->name`;
  `jl_any_type` if walked to Any; `NULL` if truncated.

Migrations in `subtype.c`, `typemap.c`, `rtutils.c`, `staticdata_utils.c`,
`ast.c`, `base/reflection.jl`, `base/experimental.jl`.

**E. Dispatch.** MI breaks two fast-path assumptions:

- `METHOD_SIG_LATEST_ONLY` and the cache fast-paths (`jl_mt_assoc_by_type`,
  `jl_method_lookup`, `jl_lookup_generic_`'s `call_cache` LOOP_BODY,
  `ml_matches`' leaf check) are short-circuited when any query parameter
  is MI (`dt_has_mi`).
- **MI tie-break in `ml_matches`:** pick the `FULLY_COVERS` match that
  dominates every other on every MI parameter (positions ≤ everywhere,
  strictly < somewhere). Otherwise standard ambiguity applies.
- `cache_method` now checks
  `entry->func.linfo->def.method == definition` in both caches.

Helpers in `gf.c`: `dt_has_mi`, `query_involves_mi`, `mi_mro_position_in`.

## 6. Known limitations

- **No MRO cache** — recomputed on every call.
- **Coarse cache disabling** — any MI-touching query bypasses all cache
  fast-paths.
- **Strict `equiv_type`** — supers svecs must match element-by-element;
  reordering supers is a redefinition.
- **Parametric and Union MI untested**.
