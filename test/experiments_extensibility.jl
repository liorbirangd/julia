########################################################################
# Thesis: Multiple Dispatch and Multiple Inheritance in Julia
# Extensibility Experiments
#
# All four configurations share the same abstract type hierarchy
# (Animal, Mammal, Domestic, Pet) and the same concrete types (Cat, Dog).
# SI configs attach Cat and Dog to Mammal only; MI configs attach them
# to both Mammal and Pet with opposite supers orderings. MD configs add
# an Action hierarchy (Play <: Action, Fetch <: Outdoor <: Action).
#
# Scenarios:
#   Baseline – initial hierarchy and methods
#   A        – insert an intermediate abstract type above both concretes
#   B        – add new methods (resolving and/or introducing ambiguity)
#   C        – add inheritance that violates C3 (configs 3 and 4 only)
#
# Configurations:
#   1 – SI + SD
#   2 – SI + MD
#   3 – MI + SD
#   4 – MI + MD
#
# Run:  julia experiments_extensibility.jl
########################################################################

const RESULTS = Ref((pass = 0, fail = 0))

function check(name::AbstractString, actual, expected)
    if isequal(actual, expected)
        println("  PASS  ", rpad(name, 32), "  => ", repr(actual))
        r = RESULTS[]; RESULTS[] = (pass = r.pass + 1, fail = r.fail)
    else
        println("  FAIL  ", rpad(name, 32), "  => expected ", repr(expected),
                ", got ", repr(actual))
        r = RESULTS[]; RESULTS[] = (pass = r.pass, fail = r.fail + 1)
    end
end

function check_ambiguous(name::AbstractString, f)
    try
        actual = f()
        println("  FAIL  ", rpad(name, 32), "  => expected ambiguity, got ", repr(actual))
        r = RESULTS[]; RESULTS[] = (pass = r.pass, fail = r.fail + 1)
    catch e
        println("  PASS  ", rpad(name, 32), "  => AMBIGUITY ($(typeof(e)))")
        r = RESULTS[]; RESULTS[] = (pass = r.pass + 1, fail = r.fail)
    end
end

function check_c3_error(name::AbstractString, f)
    try
        f()
        println("  FAIL  ", rpad(name, 32), "  => expected C3 inconsistency, no error")
        r = RESULTS[]; RESULTS[] = (pass = r.pass, fail = r.fail + 1)
    catch e
        println("  PASS  ", rpad(name, 32), "  => C3 INCONSISTENCY ($(typeof(e)))")
        r = RESULTS[]; RESULTS[] = (pass = r.pass + 1, fail = r.fail)
    end
end

bar()           = println("="^70)
section(title)  = (println(); bar(); println(title); bar())
group(title)    = println("\n-- ", title, " --")


########################################################################
# CONFIG 1: SI + SD
########################################################################

module C1_Base
abstract type Animal end
abstract type Mammal <: Animal end
abstract type Domestic <: Animal end
abstract type Pet <: Domestic end
struct Cat <: Mammal end
struct Dog <: Mammal end

act(x::Animal) = "generic"
act(x::Mammal) = "mammal"
end

# A: insert Carnivore between Mammal and {Cat, Dog}
module C1_A
abstract type Animal end
abstract type Mammal <: Animal end
abstract type Carnivore <: Mammal end
abstract type Domestic <: Animal end
abstract type Pet <: Domestic end
struct Cat <: Carnivore end
struct Dog <: Carnivore end

act(x::Animal) = "generic"
act(x::Mammal) = "mammal"
end

# B: add act(::Cat)
module C1_B
abstract type Animal end
abstract type Mammal <: Animal end
abstract type Domestic <: Animal end
abstract type Pet <: Domestic end
struct Cat <: Mammal end
struct Dog <: Mammal end

act(x::Animal) = "generic"
act(x::Mammal) = "mammal"
act(x::Cat) = "cat"
end

section("CONFIG 1 -- SI + SD")

group("Baseline")
check("Cat", C1_Base.act(C1_Base.Cat()), "mammal")
check("Dog", C1_Base.act(C1_Base.Dog()), "mammal")

group("A -- insert Carnivore above {Cat, Dog}")
check("Cat", C1_A.act(C1_A.Cat()), "mammal")
check("Dog", C1_A.act(C1_A.Dog()), "mammal")

group("B -- add act(::Cat)")
check("Cat", C1_B.act(C1_B.Cat()), "cat")
check("Dog", C1_B.act(C1_B.Dog()), "mammal")


########################################################################
# CONFIG 2: SI + MD
########################################################################

module C2_Base
abstract type Animal end
abstract type Mammal <: Animal end
abstract type Domestic <: Animal end
abstract type Pet <: Domestic end
struct Cat <: Mammal end
struct Dog <: Mammal end

abstract type Action end
abstract type Outdoor <: Action end
struct Play <: Action end
struct Fetch <: Outdoor end

interact(a::Animal, x::Action)  = "Animal x Action"
interact(a::Mammal, x::Action)  = "Mammal x Action"
interact(a::Animal, x::Outdoor) = "Animal x Outdoor"
interact(a::Pet,    x::Action)  = "Pet x Action"
end

# A: insert Carnivore between Mammal and {Cat, Dog}
module C2_A
abstract type Animal end
abstract type Mammal <: Animal end
abstract type Carnivore <: Mammal end
abstract type Domestic <: Animal end
abstract type Pet <: Domestic end
struct Cat <: Carnivore end
struct Dog <: Carnivore end

abstract type Action end
abstract type Outdoor <: Action end
struct Play <: Action end
struct Fetch <: Outdoor end

interact(a::Animal, x::Action)  = "Animal x Action"
interact(a::Mammal, x::Action)  = "Mammal x Action"
interact(a::Animal, x::Outdoor) = "Animal x Outdoor"
interact(a::Pet,    x::Action)  = "Pet x Action"
end

# B: add interact(::Mammal, ::Outdoor) resolving the baseline ambiguity,
#    and interact(::Cat, ::Action) introducing a new ambiguity for (Cat, Fetch)
module C2_B
abstract type Animal end
abstract type Mammal <: Animal end
abstract type Domestic <: Animal end
abstract type Pet <: Domestic end
struct Cat <: Mammal end
struct Dog <: Mammal end

abstract type Action end
abstract type Outdoor <: Action end
struct Play <: Action end
struct Fetch <: Outdoor end

interact(a::Animal, x::Action)  = "Animal x Action"
interact(a::Mammal, x::Action)  = "Mammal x Action"
interact(a::Animal, x::Outdoor) = "Animal x Outdoor"
interact(a::Pet,    x::Action)  = "Pet x Action"
interact(a::Mammal, x::Outdoor) = "Mammal x Outdoor"
interact(a::Cat,    x::Action)  = "Cat x Action"
end

section("CONFIG 2 -- SI + MD")

group("Baseline")
check("Cat x Play",  C2_Base.interact(C2_Base.Cat(), C2_Base.Play()),  "Mammal x Action")
check("Dog x Play",  C2_Base.interact(C2_Base.Dog(), C2_Base.Play()),  "Mammal x Action")
check_ambiguous("Cat x Fetch", () -> C2_Base.interact(C2_Base.Cat(), C2_Base.Fetch()))
check_ambiguous("Dog x Fetch", () -> C2_Base.interact(C2_Base.Dog(), C2_Base.Fetch()))

group("A -- insert Carnivore above {Cat, Dog}")
check("Cat x Play",  C2_A.interact(C2_A.Cat(), C2_A.Play()),  "Mammal x Action")
check("Dog x Play",  C2_A.interact(C2_A.Dog(), C2_A.Play()),  "Mammal x Action")
check_ambiguous("Cat x Fetch", () -> C2_A.interact(C2_A.Cat(), C2_A.Fetch()))
check_ambiguous("Dog x Fetch", () -> C2_A.interact(C2_A.Dog(), C2_A.Fetch()))

group("B -- add interact(::Mammal, ::Outdoor) [resolves] and interact(::Cat, ::Action) [introduces]")
check("Dog x Fetch", C2_B.interact(C2_B.Dog(), C2_B.Fetch()), "Mammal x Outdoor")
check_ambiguous("Cat x Fetch", () -> C2_B.interact(C2_B.Cat(), C2_B.Fetch()))


########################################################################
# CONFIG 3: MI + SD
########################################################################

module C3_Base
abstract type Animal end
abstract type Mammal <: Animal end
abstract type Domestic <: Animal end
abstract type Pet <: Domestic end
struct Cat <: Mammal, Pet end   # MRO: [Cat, Mammal, Pet, Domestic, Animal]
struct Dog <: Pet, Mammal end   # MRO: [Dog, Pet, Domestic, Mammal, Animal]

act(x::Animal)   = "generic"
act(x::Mammal)   = "mammal"
act(x::Domestic) = "domestic"
end

# A: insert Carnivore between Mammal and {Cat, Dog}
module C3_A
abstract type Animal end
abstract type Mammal <: Animal end
abstract type Carnivore <: Mammal end
abstract type Domestic <: Animal end
abstract type Pet <: Domestic end
struct Cat <: Carnivore, Pet end   # MRO: [Cat, Carnivore, Mammal, Pet, Domestic, Animal]
struct Dog <: Pet, Carnivore end   # MRO: [Dog, Pet, Domestic, Carnivore, Mammal, Animal]

act(x::Animal)   = "generic"
act(x::Mammal)   = "mammal"
act(x::Domestic) = "domestic"
end

# B: add act(::Pet)
module C3_B
abstract type Animal end
abstract type Mammal <: Animal end
abstract type Domestic <: Animal end
abstract type Pet <: Domestic end
struct Cat <: Mammal, Pet end
struct Dog <: Pet, Mammal end

act(x::Animal)   = "generic"
act(x::Mammal)   = "mammal"
act(x::Domestic) = "domestic"
act(x::Pet)      = "pet"
end

section("CONFIG 3 -- MI + SD")

group("Baseline")
check("Cat", C3_Base.act(C3_Base.Cat()), "mammal")
check("Dog", C3_Base.act(C3_Base.Dog()), "domestic")

group("A -- insert Carnivore above {Cat, Dog}")
check("Cat", C3_A.act(C3_A.Cat()), "mammal")
check("Dog", C3_A.act(C3_A.Dog()), "domestic")

group("B -- add act(::Pet)")
check("Cat", C3_B.act(C3_B.Cat()), "mammal")
check("Dog", C3_B.act(C3_B.Dog()), "pet")

group("C -- add Pet <: Mammal (C3 violation)")
check_c3_error("Pet <: Domestic, Mammal", () -> @eval module C3_C
    abstract type Animal end
    abstract type Mammal <: Animal end
    abstract type Domestic <: Animal end
    abstract type Pet <: Domestic, Mammal end
    struct Cat <: Mammal, Pet end
    struct Dog <: Pet, Mammal end

    act(x::Animal)   = "generic"
    act(x::Mammal)   = "mammal"
    act(x::Domestic) = "domestic"
end)


########################################################################
# CONFIG 4: MI + MD
########################################################################

module C4_Base
abstract type Animal end
abstract type Mammal <: Animal end
abstract type Domestic <: Animal end
abstract type Pet <: Domestic end
struct Cat <: Mammal, Pet end   # MRO: [Cat, Mammal, Pet, Domestic, Animal]
struct Dog <: Pet, Mammal end   # MRO: [Dog, Pet, Domestic, Mammal, Animal]

abstract type Action end
abstract type Outdoor <: Action end
struct Play <: Action end
struct Fetch <: Outdoor end

interact(a::Animal, x::Action)  = "Animal x Action"
interact(a::Mammal, x::Action)  = "Mammal x Action"
interact(a::Animal, x::Outdoor) = "Animal x Outdoor"
interact(a::Pet,    x::Action)  = "Pet x Action"

end

# A: insert Carnivore between Mammal and {Cat, Dog}
module C4_A
abstract type Animal end
abstract type Mammal <: Animal end
abstract type Carnivore <: Mammal end
abstract type Domestic <: Animal end
abstract type Pet <: Domestic end
struct Cat <: Carnivore, Pet end   # MRO: [Cat, Carnivore, Mammal, Pet, Domestic, Animal]
struct Dog <: Pet, Carnivore end   # MRO: [Dog, Pet, Domestic, Carnivore, Mammal, Animal]

abstract type Action end
abstract type Outdoor <: Action end
struct Play <: Action end
struct Fetch <: Outdoor end

interact(a::Animal, x::Action)  = "Animal x Action"
interact(a::Mammal, x::Action)  = "Mammal x Action"
interact(a::Animal, x::Outdoor) = "Animal x Outdoor"
interact(a::Pet,    x::Action)  = "Pet x Action"
end

# B: add interact(::Cat, ::Outdoor) [resolves Cat x Fetch ambiguity]
#    and interact(::Dog, ::Action) [introduces a new ambiguity for Dog x Fetch]
module C4_B
abstract type Animal end
abstract type Mammal <: Animal end
abstract type Domestic <: Animal end
abstract type Pet <: Domestic end
struct Cat <: Mammal, Pet end
struct Dog <: Pet, Mammal end

abstract type Action end
abstract type Outdoor <: Action end
struct Play <: Action end
struct Fetch <: Outdoor end


interact(a::Animal, x::Action)  = "Animal x Action"
interact(a::Mammal, x::Action)  = "Mammal x Action"
interact(a::Animal, x::Outdoor) = "Animal x Outdoor"
interact(a::Pet,    x::Action)  = "Pet x Action"
interact(a::Pet,    x::Outdoor) = "Pet x Outdoor"
interact(a::Animal,    x::Play)  = "Animal x Play"
end

section("CONFIG 4 -- MI + MD")

group("Baseline")
check("Cat x Play",  C4_Base.interact(C4_Base.Cat(), C4_Base.Play()),  "Mammal x Action")
check("Dog x Play",  C4_Base.interact(C4_Base.Dog(), C4_Base.Play()),  "Pet x Action")
check_ambiguous("Cat x Fetch", () -> C4_Base.interact(C4_Base.Cat(), C4_Base.Fetch()))
check_ambiguous("Dog x Fetch", () -> C4_Base.interact(C4_Base.Dog(), C4_Base.Fetch()))

group("A -- insert Carnivore above {Cat, Dog}")
check("Cat x Play",  C4_A.interact(C4_A.Cat(), C4_A.Play()),  "Mammal x Action")
check("Dog x Play",  C4_A.interact(C4_A.Dog(), C4_A.Play()),  "Pet x Action")
check_ambiguous("Cat x Fetch", () -> C4_A.interact(C4_A.Cat(), C4_A.Fetch()))
check_ambiguous("Dog x Fetch", () -> C4_A.interact(C4_A.Dog(), C4_A.Fetch()))

group("B -- add interact(::Cat, ::Outdoor) [resolves] and interact(::Dog, ::Action) [introduces]")
check("Dog x Fetch", C4_B.interact(C4_B.Dog(), C4_B.Fetch()), "Pet x Outdoor")
check_ambiguous("Cat x Play", () -> C4_B.interact(C4_B.Cat(), C4_B.Play()))
check_ambiguous("Dog x Play", () -> C4_B.interact(C4_B.Dog(), C4_B.Play()))


group("C -- add Pet <: Mammal (C3 violation)")
check_c3_error("Pet <: Domestic, Mammal", () -> @eval module C4_C
    abstract type Animal end
    abstract type Mammal <: Animal end
    abstract type Domestic <: Animal end
    abstract type Pet <: Domestic, Mammal end
    struct Cat <: Mammal, Pet end
    struct Dog <: Pet, Mammal end

    abstract type Action end
    abstract type Outdoor <: Action end
    struct Play <: Action end
    struct Fetch <: Outdoor end

    interact(a::Animal, x::Action)  = "Animal x Action"
    interact(a::Mammal, x::Action)  = "Mammal x Action"
    interact(a::Pet,    x::Action)  = "Pet x Action"
    interact(a::Animal, x::Outdoor) = "Animal x Outdoor"
    interact(a::Mammal, x::Outdoor) = "Mammal x Outdoor"
end)


########################################################################
# REFACTORING (MI + MD): introduce Carnivore <: Mammal above {Cat, Dog}
# and move interact(::Mammal, ::Action) to interact(::Carnivore, ::Action)
########################################################################

module Refactor
abstract type Animal end
abstract type Mammal <: Animal end
abstract type Carnivore <: Mammal end
abstract type Domestic <: Animal end
abstract type Pet <: Domestic end
struct Cat <: Carnivore, Pet end   # MRO: [Cat, Carnivore, Mammal, Pet, Domestic, Animal]
struct Dog <: Pet, Carnivore end   # MRO: [Dog, Pet, Domestic, Carnivore, Mammal, Animal]

abstract type Action end
abstract type Outdoor <: Action end
struct Play <: Action end
struct Fetch <: Outdoor end

interact(a::Animal,    x::Action)  = "Animal x Action"
interact(a::Carnivore, x::Action)  = "Carnivore x Action"
interact(a::Animal,    x::Outdoor) = "Animal x Outdoor"
interact(a::Pet,       x::Action)  = "Pet x Action"
end

section("REFACTORING (MI + MD) -- introduce Carnivore and move Mammal x Action to Carnivore x Action")
check("Cat x Play",  Refactor.interact(Refactor.Cat(), Refactor.Play()),  "Carnivore x Action")
check("Dog x Play",  Refactor.interact(Refactor.Dog(), Refactor.Play()),  "Pet x Action")
check_ambiguous("Cat x Fetch", () -> Refactor.interact(Refactor.Cat(), Refactor.Fetch()))
check_ambiguous("Dog x Fetch", () -> Refactor.interact(Refactor.Dog(), Refactor.Fetch()))


println()
bar()
let r = RESULTS[]
    println("SUMMARY: $(r.pass) passed, $(r.fail) failed")
    bar()
    r.fail == 0 || error("$(r.fail) test(s) failed")
end
