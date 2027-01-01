# Saved results of the examples.
#
# A page runs its `@example`, `@repl`, `@setup` and `@eval` blocks only if their code has
# changed since the results in store. The other pages show the stored results, which takes no
# measurable time. The pages to run are shared between several processes.
#
# The unit is the page, since its blocks share their variables. Its key is the code of its
# blocks, hidden lines included, and the files of `HELPERS`, that is docs/page_setup.jl and
# `src/`: correcting a sentence keeps the results. The results of a page are one JSON file, `docs/.results/pages/<page>.json`. The
# folder is git-ignored, and shared through the branch `docs-results` of the repository.
#
# Environment variables:
#   DOCS_RESULTS   auto    run the pages whose code has changed (default)
#                  all     run every page
#                  off     do not use this file: Documenter runs every page, one by one
#   DOCS_WORKERS   number of processes (default: from the number of cores and the memory)
#   DOCS_OFFLINE   true: do not read the branch `docs-results`
# On CI, see `ci_mode` and `ci_publishes` below. The whole is described in docs/README.md.
module SavedResults

using Dates: Dates, UTC, now
using Distributed: Distributed, addprocs, remotecall_fetch, rmprocs, @spawnat
using Documenter: Documenter
using DocumenterVitepress: DocumenterVitepress
using JSON: JSON
using Markdown: Markdown
using MarkdownAST: MarkdownAST, Node
using SHA: sha256

const FORMAT = 1                 # to be raised when the content of the JSON files changes
const BRANCH = "docs-results"
const STORE = joinpath(@__DIR__, ".results")
const SETUP = joinpath(@__DIR__, "page_setup.jl")
# These files change the results of every page.
const HELPERS = [
    SETUP;
    sort!([
        joinpath(dir, f) for (dir, _, files) in walkdir(joinpath(@__DIR__, "..", "src")) for
        f in files if endswith(f, ".jl")
    ])
]
const REPOSITORY = "control-toolbox/OptimalControl.jl"
const GB_PER_WORKER = 4      # measured without a GPU: up to 3.5 GB, on GitHub (16 GB)

# ── Blocks of a page ─────────────────────────────────────────────────────────────────────

const RUNNERS = [
    r"^@example" => Documenter.Expanders.ExampleBlocks,
    r"^@repl" => Documenter.Expanders.REPLBlocks,
    r"^@setup" => Documenter.Expanders.SetupBlocks,
    r"^@eval" => Documenter.Expanders.EvalBlocks,
]
function runner(node::Node)
    node.element isa MarkdownAST.CodeBlock || return nothing
    k = findfirst(((regex, _),) -> occursin(regex, node.element.info), RUNNERS)
    return k === nothing ? nothing : RUNNERS[k].second
end
function is_meta(node::Node)
    return node.element isa MarkdownAST.CodeBlock && startswith(node.element.info, "@meta")
end

# The blocks that Documenter runs, in its order: it looks inside these containers only.
const CONTAINERS = Union{
    MarkdownAST.Admonition,MarkdownAST.BlockQuote,MarkdownAST.Item,MarkdownAST.List
}
function blocks(node::Node, found=Node[])
    for child in node.children
        (is_meta(child) || runner(child) !== nothing) && push!(found, child)
        child.element isa CONTAINERS && blocks(child, found)
    end
    return found
end

# Pages that describe the build itself: always run, never saved.
describes_build(code) = occursin(r"\bversioninfo\(|\bPkg\.status\(|SavedResults\.", code)
uses_gpu(code) = occursin(r"\bCUDA\b", code)

struct PageCode
    key::String
    gpu::Bool
    guess::Float64      # of its duration, for a page without results
end

# `nothing` for a page that this file leaves to Documenter.
function page_code(page::Documenter.Page)
    io = IOBuffer()
    print(io, "format ", FORMAT, '\n')
    code = false
    for node in blocks(page.mdast)
        x = node.element
        if is_meta(node)
            for line in split(x.code, '\n')
                occursin(r"^\s*Draft\s*=\s*true", line) && return nothing
                occursin(r"^\s*ShareDefaultModule\s*=", line) && println(io, line)
            end
        else
            code = true
            print(io, "```", x.info, '\n', x.code, "\n```\n")
        end
    end
    code || return nothing
    text = String(take!(io))
    describes_build(text) && return nothing
    gpu = uses_gpu(text)     # the code of the page only: the setup loads CUDA for all
    guess = 5.0 * count(r"@def|solve\(|plot", text)
    files = copy(HELPERS)
    for (name, file) in Main.TEMPLATES
        occursin(name, text) && push!(files, file)
    end
    for file in files     # `\r` removed: the key must not depend on the system
        text *= replace(read(file, String), '\r' => "")
    end
    key = bytes2hex(sha256(replace(text, '\r' => "")))
    return PageCode(key, gpu, guess)
end

# ── Outputs: from the nodes of Documenter to JSON, and back ──────────────────────────────

# DocumenterVitepress writes one format only: keep this one.
function best(output::AbstractDict)
    rank(m) = something(DocumenterVitepress.mime_priority(m), -1.0)
    m = argmax(rank, keys(output))
    return Dict(string(m) => output[m])
end

function child_to_json(node::Node)
    x = node.element
    x isa MarkdownAST.CodeBlock && return Dict("info" => x.info, "code" => x.code)
    return Dict("output" => best(x.element))
end
function child_from_json(d)
    haskey(d, "code") && return Node(MarkdownAST.CodeBlock(d["info"], d["code"]))
    output = Dict{MIME,Any}(MIME(m) => v for (m, v) in d["output"])
    return Node(Documenter.MultiOutputElement(output))
end

function node_to_json(node::Node)
    x = node.element
    children = [child_to_json(c) for c in node.children]
    x isa Documenter.MultiOutput && return Dict("kind" => "example", "children" => children)
    x isa Documenter.MultiCodeBlock && return Dict("kind" => "repl", "children" => children)
    x isa Documenter.SetupNode && return Dict("kind" => "setup")
    x isa Documenter.EvalNode || error("this block was not run: $(typeof(x))")
    x.result === nothing && return Dict("kind" => "eval")
    markdown = Markdown.plain(convert(Markdown.MD, x.result))
    return Dict("kind" => "eval", "markdown" => markdown)
end

function show_saved!(node::Node, d)
    x = node.element
    kind = d["kind"]
    if kind == "example" || kind == "repl"
        node.element = if kind == "example"
            Documenter.MultiOutput(x)
        else
            Documenter.MultiCodeBlock(x, "julia-repl", [])
        end
        append!(node.children, [child_from_json(c) for c in d["children"]])
    elseif kind == "setup"
        node.element = Documenter.SetupNode(x.info, x.code)
    else
        md = get(d, "markdown", nothing)
        result = md === nothing ? nothing : convert(Node, Markdown.parse(md))
        node.element = Documenter.EvalNode(x, result)
    end
    return nothing
end

# ── Run a page (in a worker process) ─────────────────────────────────────────────────────

# Returns the outputs of the page, and the errors as Documenter counts them.
function run_page(name, root, source, format)
    build = mktempdir()
    doc = Documenter.Document(;
        root=root, source=source, build=build, format=format, remotes=nothing, doctest=false
    )
    src = joinpath(source, name)
    dst = joinpath(build, name)
    workdir = mkpath(dirname(dst))
    t = time()
    outputs, seconds = Any[], Float64[]
    cd(root) do
        page = Documenter.Page(src, dst, workdir)
        copy!(page.globals.meta, doc.user.meta)
        for node in blocks(page.mdast)
            meta = is_meta(node)      # before the run, which replaces the element
            stage = meta ? Documenter.Expanders.MetaBlocks : runner(node)
            s = @elapsed Base.invokelatest(
                Documenter.Selectors.runner, stage, node, page, doc
            )
            isempty(doc.internal.errors) || break
            meta && continue
            push!(outputs, node_to_json(node))
            push!(seconds, round(s; digits=2))
        end
        return Documenter.clear_modules!(page.globals.meta)
    end
    files = Dict{String,String}()     # the figures of the gallery saved by the page
    for (dir, _, names) in walkdir(Main.GALLERY_STAGING), f in names
        path = joinpath(dir, f)
        files[replace(relpath(path, Main.GALLERY_STAGING), '\\' => '/')] = read(
            path, String
        )
        rm(path)
    end
    return (;
        outputs,
        seconds,
        files,
        errors=collect(doc.internal.errors),
        total=round(time() - t; digits=1),
        memory=round(Sys.maxrss() / 2^30; digits=1),
    )
end

# ── Which pages to run, and where ────────────────────────────────────────────────────────

is_ci() = get(ENV, "CI", "false") == "true"
event() = is_ci() ? get(ENV, "GITHUB_EVENT_NAME", "") : ""
ref_name() = is_ci() ? get(ENV, "GITHUB_REF_NAME", "") : ""
of_pull_request() = event() == "pull_request"    # also a run started by a label (CTActions)

# Every page is run by the weekly run, by a run started by hand, and by the documentation of
# the pull request of a release (branch `release/...`).
function ci_mode()
    is_ci() || return "auto"
    all =
        startswith(ref_name(), "release/") ||
        event() == "schedule" ||
        (event() == "workflow_dispatch" && ref_name() == "main")
    return all ? "all" : "auto"
end
mode() = get(ENV, "DOCS_RESULTS", ci_mode())

# The results of `main` and of the pull request of a release are published, not those of
# another pull request.
function ci_publishes()
    is_ci() && get(ENV, "GITHUB_REPOSITORY", "") == REPOSITORY || return false
    startswith(ref_name(), "release/") && return true
    return !of_pull_request() && ref_name() == "main"
end

# What the pages themselves test.
gpu_available() = isdefined(Main, :CUDA) && Main.CUDA.functional()

function number_of_workers(n)
    haskey(ENV, "DOCS_WORKERS") && return clamp(parse(Int, ENV["DOCS_WORKERS"]), 1, n)
    memory = floor(Int, Sys.free_memory() / 2^30 / GB_PER_WORKER)
    return clamp(min(Sys.CPU_THREADS, memory), 1, min(n, 8))
end

run_id() = get(ENV, "GITHUB_RUN_ID", "")

# A page that uses the GPU is worth running again where there is one, if its results come
# from a machine without.
function up_to_date(saved, code::PageCode, mode, gpu)
    saved === nothing && return false
    saved["key"] == code.key || return false
    code.gpu && gpu && !saved["gpu"] && return false
    mode == "all" || return true
    return !isempty(run_id()) && saved["run"] == run_id()     # the GPU pass of the same run
end

# In mode `all`, a page that uses the GPU is also run where there is none, as a test: the
# results from a GPU in store stay the ones shown.
function keeps_gpu_results(saved, code::PageCode, gpu)
    return saved !== nothing && saved["key"] == code.key && code.gpu && !gpu && saved["gpu"]
end

# ── Store ────────────────────────────────────────────────────────────────────────────────

function path_of(name, store=STORE)
    return joinpath(store, "pages", replace(name, '\\' => '/', r"\.md$" => "") * ".json")
end
function load(name)
    file = path_of(name)
    isfile(file) || return nothing
    try
        return JSON.parsefile(file)
    catch err
        @warn "SavedResults: $file cannot be read, the page is run again" err
        return nothing
    end
end
function save(name, saved, store=STORE)
    file = path_of(name, store)
    mkpath(dirname(file))
    open(io -> JSON.print(io, saved, 1), file, "w")
    return nothing
end

# The output of a command. An error gives what the command says, never the command itself: once
# it has an `env`, Julia prints it with the whole environment, and the logs are public.
function output_of(cmd)
    out, err = IOBuffer(), IOBuffer()
    process = try
        run(pipeline(ignorestatus(cmd); stdout=out, stderr=err))
    catch
        nothing    # its error, too, holds the command
    end
    process === nothing && error("the command could not be started")
    success(process) || error("exit code $(process.exitcode): $(strip(String(take!(err))))")
    return String(chomp(String(take!(out))))
end

# From the root of the repository: `checkout-index` ignores what is above the current folder.
# On GitHub, the step that adds ct-registry sends every https://github.com/ address to SSH, with
# a key that cannot write here. The longest `insteadOf` wins: this one keeps the address of this
# repository as it is, and the push uses the token of the checkout.
function git(args...; env=[])
    url = "https://github.com/$REPOSITORY"
    cmd = `git -C $(dirname(@__DIR__)) -c url.$url.insteadOf=$url $args`
    return output_of(addenv(cmd, env...))
end

# Extract the branch in `dir`; returns its commit, or `nothing` if there is no such branch.
function fetch_branch(dir)
    try
        git("fetch", "--quiet", "--depth=1", "origin", BRANCH)
    catch
        return nothing
    end
    commit = git("rev-parse", "FETCH_HEAD")
    mktempdir() do tmp
        env = ["GIT_INDEX_FILE" => joinpath(tmp, "index")]
        git("read-tree", commit; env)
        return git("checkout-index", "--all", "--force", "--prefix=$(mkpath(dir))/"; env)
    end
    return commit
end

# The branch wins over the local store only where the local key is not the one needed.
function fetch_store(codes)
    get(ENV, "DOCS_OFFLINE", "false") == "true" && return nothing
    mktempdir() do dir
        commit = fetch_branch(dir)
        if commit === nothing
            @info "SavedResults: no branch `$BRANCH` to read"
            return nothing
        end
        for (name, code) in codes
            theirs = path_of(name, dir)
            isfile(theirs) || continue
            ours = load(name)
            if ours === nothing || ours["key"] != code.key
                mkpath(dirname(path_of(name)))
                cp(theirs, path_of(name); force=true)
            end
        end
        return isdir(joinpath(dir, "manifests")) &&
               for f in readdir(joinpath(dir, "manifests"))
            target = joinpath(mkpath(joinpath(STORE, "manifests")), f)
            isfile(target) || cp(joinpath(dir, "manifests", f), target)
        end
    end
    return nothing
end

# One commit without parent: the branch has no history, so it does not grow. The new results
# are put on top of the branch as it is now, and the push is refused if it moves meanwhile.
function publish(names, pages)
    isempty(names) && return nothing
    for attempt in 1:3
        try
            mktempdir() do tmp
                dir = mkpath(joinpath(tmp, "store"))
                parent = fetch_branch(dir)
                for name in names
                    save(name, load(name), dir)
                end
                clean(dir, pages)
                env = [
                    "GIT_INDEX_FILE" => joinpath(tmp, "index"),
                    "GIT_AUTHOR_NAME" => "github-actions[bot]",
                    "GIT_AUTHOR_EMAIL" => "github-actions[bot]@users.noreply.github.com",
                    "GIT_COMMITTER_NAME" => "github-actions[bot]",
                    "GIT_COMMITTER_EMAIL" => "github-actions[bot]@users.noreply.github.com",
                ]
                root = git("rev-parse", "--absolute-git-dir")
                add = `git --git-dir=$root --work-tree=$dir add --all --force .`
                output_of(setenv(addenv(add, env...); dir))
                tree = git("write-tree"; env)
                message = "Results of the documentation, commit $(this_commit())"
                commit = git("commit-tree", tree, "-m", message; env)
                lease = "--force-with-lease=refs/heads/$BRANCH:$(something(parent, ""))"
                return git("push", "--quiet", lease, "origin", "$commit:refs/heads/$BRANCH")
            end
            @info "SavedResults: $(length(names)) page(s) published on `$BRANCH`"
            return nothing
        catch err
            attempt == 3 &&
                @warn "SavedResults: the results could not be published" reason = sprint(
                    showerror, err
                )
        end
    end
    return nothing
end

# Remove the results of the pages that no longer exist, and the manifests not used any more.
function clean(dir, pages)
    kept = Set(path_of(name, dir) for name in pages)
    used = Set{String}()
    for (d, _, files) in walkdir(joinpath(dir, "pages")), f in files
        file = joinpath(d, f)
        file in kept ? push!(used, JSON.parsefile(file)["manifest"] * ".toml") : rm(file)
    end
    manifests = mkpath(joinpath(dir, "manifests"))
    for f in used
        source = joinpath(STORE, "manifests", f)
        isfile(source) && cp(source, joinpath(manifests, f); force=true)
    end
    foreach(f -> f in used || rm(joinpath(manifests, f)), readdir(manifests))
    return nothing
end

function this_commit()
    try
        return git("rev-parse", "--short=9", "HEAD")
    catch
        return "unknown"
    end
end

# The manifest of the run, stored once under its hash.
function save_manifest()
    file = joinpath(dirname(Base.active_project()), "Manifest.toml")
    isfile(file) || return "none"
    hash = bytes2hex(sha256(read(file)))[1:12]
    cp(file, joinpath(mkpath(joinpath(STORE, "manifests")), "$hash.toml"); force=true)
    return hash
end

# ── Stages added to Documenter ───────────────────────────────────────────────────────────

const SAVED = IdDict{Documenter.Page,Vector{Any}}()    # outputs left to show, per page
const SUMMARY = Ref{Any}(nothing)

# Just before the pages are expanded: run those that need it.
abstract type RunPages <: Documenter.Builder.DocumentPipeline end
Documenter.Selectors.order(::Type{RunPages}) = 1.9
function Documenter.Selectors.runner(::Type{RunPages}, doc::Documenter.Document)
    empty!(SAVED)
    m = mode()
    m in ("auto", "all", "off") || error("DOCS_RESULTS is \"$m\", not auto, all or off")
    (m == "off" || doc.user.draft || doc.user.doctest === :only) && return nothing

    codes = Dict{String,PageCode}()
    for (name, page) in doc.blueprint.pages
        code = page_code(page)
        code === nothing || (codes[name] = code)
    end
    fetch_store(codes)
    gpu = gpu_available()
    old = Dict(name => load(name) for name in keys(codes))
    stale = [n for (n, code) in codes if !up_to_date(old[n], code, m, gpu)]
    # the longest pages first, so that no process ends long after the others
    duration(n) = old[n] === nothing ? codes[n].guess : old[n]["seconds"]
    sort!(stale; by=n -> (-duration(n), n))
    @info "SavedResults ($m): $(length(codes) - length(stale)) page(s) read, $(length(stale)) to run"
    done = isempty(stale) ? String[] : run_pages(doc, stale, codes, gpu)

    for (name, code) in codes
        saved = load(name)
        saved === nothing || saved["key"] != code.key || show_later(doc, name, saved)
    end
    ci_publishes() && publish(done, keys(codes))
    SUMMARY[] = sort!([name => load(name) for name in keys(codes)]; by=first)
    return nothing
end

function show_later(doc, name, saved)
    SAVED[doc.blueprint.pages[name]] = copy(saved["outputs"])
    for (file, content) in saved["files"]
        path = joinpath(Main.GALLERY_STAGING, file)
        mkpath(dirname(path))
        write(path, content)
    end
    return nothing
end

function run_pages(doc, stale, codes, gpu)
    n = number_of_workers(length(stale))
    manifest, commit = save_manifest(), this_commit()
    root, source, format = doc.user.root, doc.user.source, doc.user.format
    t0 = time()
    workers = addprocs(n; exeflags=`--project=$(Base.active_project()) --startup-file=no`)
    done, finished = String[], 0
    # With a GPU, one process runs the pages that use it, one after the other: they would
    # share its memory, and `solve/gpu.md` shows computing times.
    on_gpu = filter(name -> gpu && codes[name].gpu, stale)
    queue = setdiff(stale, on_gpu)
    try
        @sync for w in workers
            @async begin
                remotecall_fetch(Base.include, w, Main, SETUP)
                remotecall_fetch(Base.include, w, Main, @__FILE__)
                while true
                    mine = w == first(workers) && !isempty(on_gpu) ? on_gpu : queue
                    isempty(mine) && break
                    name = popfirst!(mine)
                    r = remotecall_fetch(run_on_worker, w, name, root, source, format)
                    if isempty(r.errors)
                        page = Dict(
                            "key" => codes[name].key,
                            "outputs" => r.outputs,
                            "block_seconds" => r.seconds,
                            "seconds" => r.total,
                            "files" => r.files,
                            "gpu" => gpu,
                            "date" => string(now(UTC)),
                            "commit" => commit,
                            "julia" => string(VERSION),
                            "manifest" => manifest,
                            "run" => run_id(),
                        )
                        if !keeps_gpu_results(load(name), codes[name], gpu)
                            save(name, page)
                            push!(done, name)
                        end
                    else
                        # makedocs stops before rendering, as for a page that it runs itself
                        union!(doc.internal.errors, r.errors)
                        leave_as_draft!(doc.blueprint.pages[name])
                    end
                    mark = isempty(r.errors) ? "✓" : "✗"
                    k = (finished += 1)
                    println(
                        stderr,
                        "  $mark [$k/$(length(stale))] $name  $(r.total) s (process $w, $(r.memory) GB)",
                    )
                    flush(stderr)
                end
            end
        end
    finally
        rmprocs(workers)
    end
    minutes = round((time() - t0) / 60; digits=1)
    @info "SavedResults: $finished page(s) run in $minutes min by $n process(es)"
    return done
end

# Called by name, since the module of a worker is loaded after the start of the task.
run_on_worker(args...) = Base.invokelatest(getfield(Main, :SavedResults).run_page, args...)

function leave_as_draft!(page)
    for node in blocks(page.mdast)
        is_meta(node) || Documenter.create_draft_result!(node)
    end
    return nothing
end

# When a page is expanded: show the saved results of a block instead of running it. A subtype
# of `NestedExpanderPipeline`, to reach the blocks inside lists and admonitions too.
abstract type SavedBlocks <: Documenter.Expanders.NestedExpanderPipeline end
Documenter.Selectors.order(::Type{SavedBlocks}) = 2.5
function Documenter.Selectors.matcher(::Type{SavedBlocks}, node, page, doc)
    return runner(node) !== nothing && haskey(SAVED, page)
end
function Documenter.Selectors.runner(::Type{SavedBlocks}, node, page, doc)
    return show_saved!(node, popfirst!(SAVED[page]))
end

# ── Table of the page "About" ────────────────────────────────────────────────────────────

# When, from which commit and with which versions the results shown were computed. The
# manifests are copied into the site: the branch keeps only those of its current results.
function table()
    SUMMARY[] === nothing && return HTML(
        "<p>The examples of this site were all run by this build, in the environment above.</p>",
    )
    io = IOBuffer()
    print(io, "<table><thead><tr>")
    foreach(h -> print(io, "<th>", h, "</th>"), COLUMNS)
    print(io, "</tr></thead><tbody>")
    for (name, s) in SUMMARY[]
        s === nothing && continue
        commit, manifest = s["commit"], s["manifest"] * ".toml"
        file = joinpath(STORE, "manifests", manifest)
        link = "none"
        if isfile(file)
            target = mkpath(joinpath(Main.GALLERY_STAGING, "assets", "manifests"))
            cp(file, joinpath(target, manifest); force=true)
            link = "<a href=\"assets/manifests/$manifest\" download>Manifest</a>"
        end
        cells = (
            "<code>$(replace(name, '\\' => '/', r"\.md$" => ""))</code>",
            replace(first(s["date"], 16), "T" => " "),
            "<a href=\"https://github.com/$REPOSITORY/commit/$commit\">$commit</a>",
            s["julia"],
            s["gpu"] ? "yes" : "no",
            link,
        )
        print(io, "<tr>")
        foreach(c -> print(io, "<td>", c, "</td>"), cells)
        print(io, "</tr>")
    end
    print(io, "</tbody></table>")
    return HTML(String(take!(io)))
end
const COLUMNS = ("Page", "Date (UTC)", "Commit", "Julia", "GPU", "Versions")

end # module
