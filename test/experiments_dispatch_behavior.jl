########################################################################
# Case study: Dispatch under SI (tree) vs MI (DAG) inheritance.
#
# Three modules share the same abstract hierarchy, the same concrete
# types, and the same method set. They differ only in *how* the two
# "compound" concretes (Eagle, Pigeon) are connected to the hierarchy:
#
#   SI     : Eagle  <: Predator         Pigeon <: Prey
#   MI     : Eagle  <: Predator, Flying  Pigeon <: Prey, Flying
#   MI_FP  : Eagle  <: Flying, Predator  Pigeon <: Flying, Prey
#
# Part 1 compares SI to MI: same methods, MI adds reachability.
# Part 2 compares MI (Predator-first) to MI_FP (Flying-first): same
# methods, C3 swaps the MRO order and changes the dispatch winner.
#
# Run:  julia experiments_dispatch_behavior.jl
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

bar()           = println("="^70)
section(title)  = (println(); bar(); println(title); bar())
group(title)    = println("\n-- ", title, " --")


module SI
abstract type Animal end
abstract type Predator <: Animal end
abstract type Prey     <: Animal end
abstract type Flying   <: Animal end
struct Lion   <: Predator end
struct Rabbit <: Prey end
struct Bat    <: Flying end
struct Eagle  <: Predator end
struct Pigeon <: Prey end

interact(::Animal,   ::Animal)   = "generic"
interact(::Predator, ::Prey)     = "hunt"
interact(::Predator, ::Predator) = "compete"
interact(::Predator, ::Flying)   = "ambush"
interact(::Flying,   ::Flying)   = "aerial"
interact(::Flying,   ::Predator) = "evade"
interact(::Lion,     ::Rabbit)   = "lion hunts rabbit"
interact(::Eagle,    ::Pigeon)   = "eagle hunts pigeon"
interact(::Lion,     ::Eagle)    = "lion-eagle standoff"
end


module MI
abstract type Animal end
abstract type Predator <: Animal end
abstract type Prey     <: Animal end
abstract type Flying   <: Animal end
struct Lion   <: Predator end
struct Rabbit <: Prey end
struct Bat    <: Flying end
struct Eagle  <: Predator, Flying end
struct Pigeon <: Prey, Flying end

interact(::Animal,   ::Animal)   = "generic"
interact(::Predator, ::Prey)     = "hunt"
interact(::Predator, ::Predator) = "compete"
interact(::Predator, ::Flying)   = "ambush"
interact(::Flying,   ::Flying)   = "aerial"
interact(::Flying,   ::Predator) = "evade"
interact(::Lion,     ::Rabbit)   = "lion hunts rabbit"
interact(::Eagle,    ::Pigeon)   = "eagle hunts pigeon"
interact(::Lion,     ::Eagle)    = "lion-eagle standoff"
end


module MI_FP
abstract type Animal end
abstract type Predator <: Animal end
abstract type Prey     <: Animal end
abstract type Flying   <: Animal end
struct Lion   <: Predator end
struct Rabbit <: Prey end
struct Bat    <: Flying end
struct Eagle  <: Flying, Predator end
struct Pigeon <: Prey, Flying end

interact(::Animal,   ::Animal)   = "generic"
interact(::Predator, ::Prey)     = "hunt"
interact(::Predator, ::Predator) = "compete"
interact(::Predator, ::Flying)   = "ambush"
interact(::Flying,   ::Flying)   = "aerial"
interact(::Flying,   ::Predator) = "evade"
interact(::Lion,     ::Rabbit)   = "lion hunts rabbit"
interact(::Eagle,    ::Pigeon)   = "eagle hunts pigeon"
interact(::Lion,     ::Eagle)    = "lion-eagle standoff"
end


section("PART 1 -- SI (tree) vs MI (DAG): same methods, MI adds Eagle/Pigeon <: Flying")

group("Exact methods: identical outcome in SI and MI")
check("SI  Lion x Rabbit",     SI.interact(SI.Lion(),     SI.Rabbit()),    "lion hunts rabbit")
check("MI  Lion x Rabbit",     MI.interact(MI.Lion(),     MI.Rabbit()),    "lion hunts rabbit")
check("SI  Eagle x Pigeon",    SI.interact(SI.Eagle(),    SI.Pigeon()),    "eagle hunts pigeon")
check("MI  Eagle x Pigeon",    MI.interact(MI.Eagle(),    MI.Pigeon()),    "eagle hunts pigeon")
check("SI  Lion x Eagle",      SI.interact(SI.Lion(),     SI.Eagle()),     "lion-eagle standoff")
check("MI  Lion x Eagle",      MI.interact(MI.Lion(),     MI.Eagle()),     "lion-eagle standoff")

group("Inherited matches that don't change (MRO ranks Predator/Prey ahead of Flying)")
check("SI  Eagle x Rabbit",    SI.interact(SI.Eagle(),    SI.Rabbit()),    "hunt")
check("MI  Eagle x Rabbit",    MI.interact(MI.Eagle(),    MI.Rabbit()),    "hunt")
check("SI  Lion x Pigeon",     SI.interact(SI.Lion(),     SI.Pigeon()),    "hunt")
check("MI  Lion x Pigeon",     MI.interact(MI.Lion(),     MI.Pigeon()),    "hunt")
check("SI  Eagle x Eagle",     SI.interact(SI.Eagle(),    SI.Eagle()),     "compete")
check("MI  Eagle x Eagle",     MI.interact(MI.Eagle(),    MI.Eagle()),     "compete")
check("SI  Lion x Bat",        SI.interact(SI.Lion(),     SI.Bat()),       "ambush")
check("MI  Lion x Bat",        MI.interact(MI.Lion(),     MI.Bat()),       "ambush")
check("SI  Bat x Bat",         SI.interact(SI.Bat(),      SI.Bat()),       "aerial")
check("MI  Bat x Bat",         MI.interact(MI.Bat(),      MI.Bat()),       "aerial")

group("MI adds precision: Eagle/Pigeon now also match Flying methods")
check("SI  Pigeon x Pigeon",   SI.interact(SI.Pigeon(),   SI.Pigeon()),    "generic")
check("MI  Pigeon x Pigeon",   MI.interact(MI.Pigeon(),   MI.Pigeon()),    "aerial")
check("SI  Pigeon x Eagle",    SI.interact(SI.Pigeon(),   SI.Eagle()),     "generic")
check("MI  Pigeon x Eagle",    MI.interact(MI.Pigeon(),   MI.Eagle()),     "evade")
check("SI  Pigeon x Bat",      SI.interact(SI.Pigeon(),   SI.Bat()),       "generic")
check("MI  Pigeon x Bat",      MI.interact(MI.Pigeon(),   MI.Bat()),       "aerial")
check("SI  Bat x Pigeon",      SI.interact(SI.Bat(),      SI.Pigeon()),    "generic")
check("MI  Bat x Pigeon",      MI.interact(MI.Bat(),      MI.Pigeon()),    "aerial")


section("PART 2 -- C3 ordering: MI (Predator,Flying) vs MI_FP (Flying,Predator)")

group("Eagle x Eagle: most-specific super flips with the MRO")
check("MI    Eagle x Eagle",   MI.interact(MI.Eagle(),       MI.Eagle()),       "compete")
check("MI_FP Eagle x Eagle",   MI_FP.interact(MI_FP.Eagle(), MI_FP.Eagle()),    "aerial")

group("Eagle x Lion: Eagle's role against a plain Predator flips")
check("MI    Eagle x Lion",    MI.interact(MI.Eagle(),       MI.Lion()),        "compete")
check("MI_FP Eagle x Lion",    MI_FP.interact(MI_FP.Eagle(), MI_FP.Lion()),     "evade")

group("Eagle x Bat: predator-vs-flying flips depending on Eagle's first super")
check("MI    Eagle x Bat",     MI.interact(MI.Eagle(),       MI.Bat()),         "ambush")
check("MI_FP Eagle x Bat",     MI_FP.interact(MI_FP.Eagle(), MI_FP.Bat()),      "aerial")

group("Pigeon x Eagle: cross-cutting winner depends on both MROs")
check("MI    Pigeon x Eagle",  MI.interact(MI.Pigeon(),      MI.Eagle()),       "evade")
check("MI_FP Pigeon x Eagle",  MI_FP.interact(MI_FP.Pigeon(),MI_FP.Eagle()),    "aerial")


println()
bar()
let r = RESULTS[]
    println("SUMMARY: $(r.pass) passed, $(r.fail) failed")
    bar()
    r.fail == 0 || error("$(r.fail) test(s) failed")
end
