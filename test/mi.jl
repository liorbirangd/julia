# Multiple inheritance: type/MRO storage, dispatch correctness, C3 errors, invoke, ambiguity.

using Test

# ---- type hierarchy ----
abstract type MI_X end
abstract type MI_A <: MI_X end
abstract type MI_B <: MI_X end
struct MI_C <: MI_A, MI_B end      # supers order: A, B
struct MI_D <: MI_B, MI_A end      # supers order: B, A (mirror of C)

# Diamond hierarchy: shared apex must appear once in MRO (C3 dedup)
abstract type Diamond_Apex end
abstract type Diamond_L <: Diamond_Apex end
abstract type Diamond_R <: Diamond_Apex end
struct Diamond_Bot <: Diamond_L, Diamond_R end

@testset "MI" begin
    @testset "supers storage" begin
        @test MI_C.supers isa Core.SimpleVector
        @test length(MI_C.supers) == 2
        @test MI_C.supers[1] === MI_A
        @test MI_C.supers[2] === MI_B
        @test MI_D.supers[1] === MI_B
        @test MI_D.supers[2] === MI_A
        @test supertype(MI_C, 1) === MI_A
        @test supertype(MI_C, 2) === MI_B
        @test supertype(MI_D, 1) === MI_B
        @test supertype(MI_D, 2) === MI_A
    end

    @testset "MRO" begin
        @test collect(Base.mro(MI_C)) == [MI_C, MI_A, MI_B, MI_X, Any]
        @test collect(Base.mro(MI_D)) == [MI_D, MI_B, MI_A, MI_X, Any]
        bot_mro = collect(Base.mro(Diamond_Bot))
        @test count(==(Diamond_Apex), bot_mro) == 1
        @test count(==(Any), bot_mro) == 1
    end

    @testset "subtype" begin
        @test MI_C <: MI_A
        @test MI_C <: MI_B
        @test MI_C <: MI_X
        @test MI_D <: MI_A
        @test MI_D <: MI_B
        @test !(MI_A <: MI_B)
        @test !(MI_B <: MI_A)
    end

    # ---- single-dispatch ----
    @testset "SD sticky-bug" begin
        @eval sd_sticky(::MI_B) = "B"
        @test sd_sticky(MI_C()) == "B"
        @eval sd_sticky(::MI_A) = "A"  # earlier in C's MRO; takes over
        @test sd_sticky(MI_C()) == "A"
        @eval sd_sticky(::MI_C) = "C"  # most specific; takes over
        @test sd_sticky(MI_C()) == "C"
    end

    @testset "SD definition-order independence" begin
        @eval sd_orderA(::MI_A) = "A"
        @eval sd_orderA(::MI_B) = "B"
        @eval sd_orderA(::MI_C) = "C"
        @eval sd_orderB(::MI_C) = "C"
        @eval sd_orderB(::MI_B) = "B"
        @eval sd_orderB(::MI_A) = "A"
        @test sd_orderA(MI_C()) == sd_orderB(MI_C()) == "C"
    end

    @testset "SD supers ordering" begin
        @eval sd_supers(::MI_A) = "A"
        @eval sd_supers(::MI_B) = "B"
        @test sd_supers(MI_C()) == "A"   # C <: A, B → A first in MRO
        @test sd_supers(MI_D()) == "B"   # D <: B, A → B first in MRO
    end

    @testset "SD takeover only when more specific" begin
        @eval sd_takeover(::MI_A) = "A"
        @test sd_takeover(MI_C()) == "A"
        @eval sd_takeover(::MI_B) = "B"  # later in C's MRO; A still wins
        @test sd_takeover(MI_C()) == "A"
        @eval sd_takeover(::MI_C) = "C"  # subtype; takes over
        @test sd_takeover(MI_C()) == "C"
    end

    # ---- multiple-dispatch ----
    @testset "MD sticky-bug" begin
        @eval md_sticky(::MI_B, ::MI_B) = "BB"
        @test md_sticky(MI_C(), MI_C()) == "BB"
        @eval md_sticky(::MI_A, ::MI_A) = "AA"
        @test md_sticky(MI_C(), MI_C()) == "AA"
        @eval md_sticky(::MI_C, ::MI_C) = "CC"
        @test md_sticky(MI_C(), MI_C()) == "CC"
    end

    @testset "MD definition-order independence" begin
        @eval md_orderA(::MI_A, ::MI_A) = "AA"
        @eval md_orderA(::MI_B, ::MI_B) = "BB"
        @eval md_orderA(::MI_C, ::MI_C) = "CC"
        @eval md_orderB(::MI_C, ::MI_C) = "CC"
        @eval md_orderB(::MI_B, ::MI_B) = "BB"
        @eval md_orderB(::MI_A, ::MI_A) = "AA"
        @test md_orderA(MI_C(), MI_C()) == md_orderB(MI_C(), MI_C()) == "CC"
    end

    @testset "MD supers ordering" begin
        @eval md_supers(::MI_A, ::MI_A) = "AA"
        @eval md_supers(::MI_B, ::MI_B) = "BB"
        @test md_supers(MI_C(), MI_C()) == "AA"
        @test md_supers(MI_D(), MI_D()) == "BB"
    end

    @testset "MD takeover only when more specific" begin
        @eval md_takeover(::MI_A, ::MI_A) = "AA"
        @test md_takeover(MI_C(), MI_C()) == "AA"
        @eval md_takeover(::MI_B, ::MI_B) = "BB"
        @test md_takeover(MI_C(), MI_C()) == "AA"
        @eval md_takeover(::MI_C, ::MI_C) = "CC"
        @test md_takeover(MI_C(), MI_C()) == "CC"
    end

    @testset "C3 inconsistency" begin
        # MI_C says [A, B]; MI_D says [B, A]. A child of both demands both orderings.
        @test_throws ErrorException @eval struct MI_C3Bad <: MI_C, MI_D end
    end

    @testset "invoke targets specific super" begin
        @eval invk(::MI_A) = "A"
        @eval invk(::MI_B) = "B"
        @test invk(MI_C()) == "A"
        @test invoke(invk, Tuple{MI_B}, MI_C()) == "B"
    end

    @testset "MD ambiguity on cross-cutting supers" begin
        @eval ambig_cross(::MI_A, ::MI_B) = "AB"
        @eval ambig_cross(::MI_B, ::MI_A) = "BA"
        # Each method is "best" for one arg by MRO; no method dominates on every arg → ambiguous.
        @test_throws MethodError ambig_cross(MI_C(), MI_C())
    end
end
