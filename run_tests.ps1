[CmdletBinding()]
param(
    [Parameter(Position = 0)][string]$GodotPath,
    [ValidateSet("all", "logic", "integration")]
    [string]$Suite = "all",
    [string[]]$Scenario = @(),
    [ValidateSet("all", "data", "spells", "effects", "barbarian", "bard", "cleric", "combat", "conditions", "classes", "persistence", "world", "ui", "check_context")]
    [string[]]$LogicGroup = @("all")
)

$ErrorActionPreference = "Stop"
$Scenario = @($Scenario | ForEach-Object { $_ -split ',' } | Where-Object { $_ })
$Project = Split-Path -Parent $MyInvocation.MyCommand.Path
if ($Suite -eq "integration" -and ($LogicGroup.Count -ne 1 -or $LogicGroup[0] -ne "all")) {
    throw "-LogicGroup requires -Suite logic or all."
}

# The Codex host can expose both PATH and Path with different casing. Windows
# treats environment keys case-insensitively, and Start-Process rejects that
# duplicate pair before it can launch Godot. Collapse it to one process-local
# key without changing the user's persistent environment.
$runnerPathValue = $env:Path
[Environment]::SetEnvironmentVariable("PATH", $null, "Process")
[Environment]::SetEnvironmentVariable("Path", $runnerPathValue, "Process")

if ([string]::IsNullOrWhiteSpace($GodotPath)) { $GodotPath = $env:GODOT_BIN }
if ([string]::IsNullOrWhiteSpace($GodotPath)) {
    # The owner's portable engine lives here even when fresh chats have no
    # GODOT_BIN or Godot entry on PATH. Keep explicit overrides authoritative.
    $projectGodotPath = Join-Path $Project ".artifacts\tools\godot\Godot_v4.7-stable_win64_console.exe"
    if (Test-Path -LiteralPath $projectGodotPath -PathType Leaf) { $GodotPath = $projectGodotPath }
}
if ([string]::IsNullOrWhiteSpace($GodotPath)) {
    $command = Get-Command godot -ErrorAction SilentlyContinue
    if ($null -eq $command) { $command = Get-Command godot4 -ErrorAction SilentlyContinue }
    if ($null -ne $command) { $GodotPath = $command.Source }
}
if ([string]::IsNullOrWhiteSpace($GodotPath)) {
    Write-Error "Godot 4.7.x was not found. Checked .artifacts\tools\godot\Godot_v4.7-stable_win64_console.exe and PATH; set GODOT_BIN or pass -GodotPath for an existing executable."
    exit 2
}
if (-not (Test-Path -LiteralPath $GodotPath -PathType Leaf)) {
    Write-Error "Godot binary was not found: $GodotPath"
    exit 2
}
$GodotPath = (Get-Item -LiteralPath $GodotPath).FullName
Write-Host "Godot: $GodotPath"

$bootstrapTimeout = if ($env:BOOTSTRAP_TIMEOUT_SECONDS) { [int]$env:BOOTSTRAP_TIMEOUT_SECONDS } else { 120 }
$parseTimeout = if ($env:PARSE_TIMEOUT_SECONDS) { [int]$env:PARSE_TIMEOUT_SECONDS } else { 60 }
$bootTimeout = if ($env:BOOT_TIMEOUT_SECONDS) { [int]$env:BOOT_TIMEOUT_SECONDS } else { 30 }
$logicTimeout = if ($env:LOGIC_TIMEOUT_SECONDS) { [int]$env:LOGIC_TIMEOUT_SECONDS } else { 300 }
$scenarioTimeout = if ($env:SCENARIO_TIMEOUT_SECONDS) { [int]$env:SCENARIO_TIMEOUT_SECONDS } else { 60 }
if ($env:TEST_LOG_DIR) {
    $logDirectory = $env:TEST_LOG_DIR
    New-Item -ItemType Directory -Force -Path $logDirectory | Out-Null
} else {
    # Keep generated logs and disposable Godot profiles inside the writable
    # project. Sandbox Temp/profile paths may not permit the engine's safe saves.
    $logDirectory = Join-Path $Project (".artifacts\tests\{0}" -f [guid]::NewGuid().ToString("N"))
    New-Item -ItemType Directory -Force -Path $logDirectory | Out-Null
}

function Quote-ProcessArgument([string]$Value) {
    if ($Value -notmatch '[\s"]') { return $Value }
    return '"' + $Value.Replace('"', '\"') + '"'
}

function Invoke-GodotCase {
    param(
        [string]$Name,
        [string]$Scene,
        [string]$Marker,
        [int]$TimeoutSeconds,
        [string[]]$ExtraArguments = @(),
        [ValidateSet("Scene", "EditorBootstrap")][string]$Mode = "Scene",
        [string]$UserDataDirectory = ""
    )
    $stdoutPath = Join-Path $logDirectory ("{0}.stdout.log" -f $Name)
    $stderrPath = Join-Path $logDirectory ("{0}.stderr.log" -f $Name)
    $godotLogPath = Join-Path $logDirectory ("{0}.godot.log" -f $Name)
    if ([string]::IsNullOrWhiteSpace($UserDataDirectory)) {
        $userDataDirectory = Join-Path $logDirectory ("{0}.user-data" -f $Name)
    } else {
        $userDataDirectory = $UserDataDirectory
    }
    New-Item -ItemType Directory -Force -Path $userDataDirectory | Out-Null
    $helperPath = Join-Path $Project "scripts\invoke_godot_case.ps1"
    $extraArgumentsEncoded = [Convert]::ToBase64String(
        [Text.Encoding]::UTF8.GetBytes(($ExtraArguments -join "`n"))
    )
    $arguments = @(
        "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", $helperPath,
        "-GodotPath", $GodotPath,
        "-Project", $Project,
        "-Mode", $Mode,
        "-GodotLogPath", $godotLogPath,
        "-StdoutPath", $stdoutPath,
        "-StderrPath", $stderrPath
    )
    if ($Mode -eq "EditorBootstrap") { $arguments += @("-SuccessMarker", $Marker) }
    if (-not [string]::IsNullOrWhiteSpace($Scene)) { $arguments += @("-Scene", $Scene) }
    if (-not [string]::IsNullOrEmpty($extraArgumentsEncoded)) {
        $arguments += @("-ExtraArgumentsEncoded", $extraArgumentsEncoded)
    }
    $argumentLine = (($arguments | ForEach-Object { Quote-ProcessArgument $_ }) -join " ")
    Write-Host ""
    Write-Host "=================================================================="
    Write-Host ">> Running: $Name"
    Write-Host "    Scene: $Scene"
    Write-Host "    Log:   $stdoutPath"
    Write-Host "=================================================================="
    # Godot maps user:// through APPDATA on Windows. Point both Windows
    # profile roots at a disposable per-scenario directory so saves/settings
    # cannot consume or alter a developer profile and every scenario starts
    # with a clean persistence surface.
    $previousAppData = $env:APPDATA
    $previousLocalAppData = $env:LOCALAPPDATA
    $env:APPDATA = $userDataDirectory
    $env:LOCALAPPDATA = $userDataDirectory
    try {
        # PowerShell 5 can lose Process.ExitCode when Start-Process owns output
        # redirection. A small child wrapper owns the files and propagates the
        # real Godot exit code to this supervisor.
        $process = Start-Process -FilePath "powershell.exe" -WorkingDirectory $Project `
            -ArgumentList $argumentLine -WindowStyle Hidden -PassThru
        $timedOut = -not $process.WaitForExit($TimeoutSeconds * 1000)
    } finally {
        $env:APPDATA = $previousAppData
        $env:LOCALAPPDATA = $previousLocalAppData
    }
    if ($timedOut) {
        # The console executable owns a separate Godot process on Windows.
        # Terminate the exact process tree so a timeout cannot strand a child
        # process or produce a delayed native crash dialog.
        $taskkill = Join-Path $env:SystemRoot "System32\taskkill.exe"
        $cleanup = Start-Process -FilePath $taskkill -ArgumentList @("/PID", $process.Id, "/T", "/F") `
            -WindowStyle Hidden -Wait -PassThru
        if ($cleanup.ExitCode -ne 0 -and -not $process.HasExited) {
            Stop-Process -Id $process.Id -Force -ErrorAction SilentlyContinue
        }
        $null = $process.WaitForExit(5000)
        $exitCode = 124
    } else {
        $process.Refresh()
        $exitCode = $process.ExitCode
        if ($null -eq $exitCode) { $exitCode = 125 }
    }
    $output = ""
    if (Test-Path -LiteralPath $stdoutPath) { $output += Get-Content -Raw -LiteralPath $stdoutPath }
    if (Test-Path -LiteralPath $stderrPath) { $output += Get-Content -Raw -LiteralPath $stderrPath }
    Write-Host $output
    $engineErrors = @($output -split "`r?`n" | Where-Object {
        ($_ -match '(^|\s)(ERROR:|SCRIPT ERROR|Parse Error|Nonexistent function|Invalid call|Invalid get index|Cannot infer)') -and
        ($_ -notmatch 'Failed to read the root certificate store')
    })
    if ($timedOut) { Write-Host ">> $Name`: FAILED (timed out after ${TimeoutSeconds}s)"; return $false }
    if ($exitCode -ne 0) { Write-Host ">> $Name`: FAILED (Godot exit code $exitCode)"; return $false }
    if ($engineErrors.Count -gt 0) {
        Write-Host ">> $Name`: FAILED (unexpected Godot engine error)"
        $engineErrors | ForEach-Object { Write-Host "    $_" }
        return $false
    }
    if ($output.IndexOf($Marker, [StringComparison]::Ordinal) -lt 0) {
        Write-Host ">> $Name`: FAILED (missing result marker: $Marker)"
        return $false
    }
    Write-Host ">> $Name`: PASSED"
    return $true
}

$failed = $false
if (-not (Invoke-GodotCase -Name "project_bootstrap" -Scene "" -Marker "PROJECT BOOTSTRAP PASSED" `
    -TimeoutSeconds $bootstrapTimeout -Mode "EditorBootstrap")) { Write-Host ">> Stopped: project bootstrap failed. Logs: $logDirectory"; exit 1 }
if (-not (Invoke-GodotCase "parse_gate" "res://scenes/parse_gate.tscn" "PARSE GATE PASSED" $parseTimeout)) { Write-Host ">> Stopped: project parsing failed. Logs: $logDirectory"; exit 1 }
if (-not (Invoke-GodotCase "boot_gate" "res://scenes/boot_gate.tscn" "BOOT GATE PASSED" $bootTimeout)) { Write-Host ">> Stopped: project boot failed. Logs: $logDirectory"; exit 1 }
$runLogic = $Suite -in @("all", "logic")
$runIntegration = $Suite -in @("all", "integration")
if ($runLogic) {
    $logicMarker = if ($LogicGroup -contains "all") { "ALL TESTS PASSED" } else { "SELECTED LOGIC TESTS PASSED" }
    if (-not (Invoke-GodotCase "logic" "res://scenes/test_runner.tscn" $logicMarker $logicTimeout @("--logic-groups=$($LogicGroup -join ',')"))) { $failed = $true }
    # Card cafa: the runner must have checked every registered check script.
    $logicLog = Join-Path $logDirectory "logic.stdout.log"
    if (-not (Test-Path $logicLog) -or -not (Select-String -Path $logicLog -Pattern 'CHECK SCRIPT GATE: \d+ registered check scripts, 0 failed' -Quiet)) {
        Write-Host ">> logic: FAILED (check script gate missing or red: a registered check file did not load/parse)"
        $failed = $true
    }
}
if ($runIntegration) {
	$scenarios = @("playtest_fixes", "combat", "party_combat", "crown_smoke", "crown_balance_fixture", "combat_ai_loop", "combat_victory", "combat_defeat", "final_encounter_round_trip", "mixed_mechanics_encounter", "spell_effect_lifetime", "jump_spell_movement", "ranger_action_flow", "ranger_natures_veil_blindsight", "wizard_capstone_cast_modes", "monk_action_flow", "fighter_second_wind", "fighter_progression", "class_building_blocks", "barbarian_action_flow", "barbarian_choice_flow", "bard_action_flow", "bard_creation_flow", "cleric_creation_flow", "cleric_action_flow", "cleric_strike_flow", "core12_shared_rules", "core12_audit_repairs", "rogue_devious_strikes", "sorcerer_subtle_spell", "sleep_spell_flow", "blindness_deafness_spell_flow", "grease_spell_flow", "spike_growth_spell_flow", "entangle_spell_flow", "black_tentacles_spell_flow", "wall_of_fire_spell_flow", "sleet_storm_spell_flow", "cloud_of_daggers_spell_flow", "cloudkill_spell_flow", "conjure_animals_spell_flow", "conjure_celestial_spell_flow", "conjure_elemental_spell_flow", "conjure_fey_spell_flow", "conjure_minor_elementals_spell_flow", "conjure_woodland_beings_spell_flow", "spirit_guardians_spell_flow", "aura_of_life_spell_flow", "beacon_of_hope_spell_flow", "divine_favor_spell_flow", "death_ward_spell_flow", "sanctuary_spell_flow", "heroism_spell_flow", "magic_weapon_spell_flow", "enhance_ability_spell_flow", "charm_person_spell_flow", "charm_monster_spell_flow", "faerie_fire_spell_flow", "fog_cloud_spell_flow", "darkness_spell_flow", "antilife_shell_spell_flow", "freedom_of_movement_spell_flow", "darkvision_spell_flow", "see_invisibility_spell_flow", "detect_magic_spell_flow", "blur_spell_flow", "detect_evil_and_good_spell_flow", "detect_poison_and_disease_spell_flow", "identify_spell_flow", "goodberry_spell_flow", "true_seeing_spell_flow", "invisibility_spell_flow", "moonbeam_spell_flow", "plant_growth_spell_flow", "barkskin_spell_flow", "mage_armor_spell_flow", "true_strike_spell_flow", "mass_cure_wounds_flow", "mass_healing_word_flow", "sorcerer_twinned_spell", "wand_magic_missiles_flow", "wand_last_charge_destruction_flow", "portable_light_source_combat_flow", "chain_lightning_target_identity_flow", "chain_lightning_mixed_targets_flow", "meteor_swarm_object_area_flow", "fire_area_object_ignition_flow", "sunburst_spell_flow", "overworld", "companion_lifecycle", "crown_composition_solo_two", "crown_composition_three_four", "main_menu_load", "dungeon", "event_dialog", "crown_event_fairy_ring", "dungeon_reentry_round_trip", "character_creation", "normal_creation_matrix", "shop", "save_load", "action_resource_round_trip", "combat_resolution", "event_choice_resolution", "event_dialog_choice_click", "character_sheet", "character_sheet_contexts", "character_value_audit")
	$scenarios += "spell_cast_stage_flow", "post_roll_die_bonus_flow", "batch_h_review_flow", "batch_i_review_flow"
    $scenarios += "combat_light_visibility_flow"
	$scenarios += "local_room_object_flow"
	$scenarios += "shared_spell_flow", "shared_spell_p1_flow", "shared_numeric_pool_flow", "shared_numeric_breakpoint_flow", "shared_timed_numeric_grant_flow", "shared_timed_numeric_cooldown_flow", "shared_timed_temporary_hp_flow", "shared_next_melee_hit_grant_flow", "shared_dice_pool_flow", "shared_numeric_pool_exchange_flow", "shared_combat_use_limits_flow", "batch_j_limits_flow", "batch_025_payment_replacement_flow", "batch_k_choices_flow", "batch_l_carriers_flow", "batch_m_dice_flow", "batch_n_recovery_flow", "batch_p_grants_flow", "batch_q_party_flow", "batch_018_progression_flow", "shared_spell_normal_controls_flow", "failed_save_numeric_bonus_flow", "s029_save_context_flow", "shared_spell_attack_bonus_flow", "weapon_attack_numeric_bonus_flow", "attack_result_adjustment_flow", "roll_token_normal_controls_flow", "ward_normal_controls_flow", "short_rest_arcane_recovery_normal_controls_flow", "numeric_pool_rest_recovery_normal_controls_flow"
	$scenarios += "crown_event_routing_flow"
	$scenarios += "batch_g_protection_flow", "batch_g_floor_flow", "check_context_flow", "runtime_connection_repairs_flow", "optional_check_filters_flow", "shared_fact_predicate_flow", "action_history_flow", "damage_history_flow", "class_level_table_flow", "formula_number_flow", "child_group_flow", "result_reducer_flow", "result_reducer_continuation_flow", "shared_distance_predicate_flow", "shared_entity_binding_flow", "s026_relationship_willingness_flow", "shared_prior_result_identity_flow", "shared_margin_hp_gate_flow", "shared_spell_outcome_maps_flow", "shared_spell_malformed_outcome_preflight_flow", "batch_027_protections_flow", "batch_020_suppression_aura_flow", "batch_021_spell_permissions_flow", "batch_022_slot_ritual_flow"
	$scenarios += "batch_028_actions_flow", "batch_029_interruption_flow", "batch_030_physical_and_movement_flow"
	$scenarios += "batch_031_linked_damage_flow"
	$scenarios += "batch_032_damage_responses_flow"
	$scenarios += "batch_033_zero_hp_flow"
	$scenarios += "batch_034_aftermath_flow"
	$scenarios += "batch_035_profile_max_hp_flow"
	$scenarios += "conversion_batch_001_flow"
	$scenarios += "conversion_batch_002_flow"
	$scenarios += "crown_sc_01_flow"
	$scenarios += "crown_sc_02_flow"
	$scenarios += "crown_sc_03_flow"
	$scenarios += "crown_sc_01_support_01_flow"
	$scenarios += "crown_sc_03_support_02_flow"
	$scenarios += "crown_sc_03_support_03_flow"
	$scenarios += "crown_sc_03_support_04_flow"
	$scenarios += "crown_sc_03_support_05_flow"
	$scenarios += "crown_sc_03_support_06_flow"
	$scenarios += "crown_sc_03_support_07_flow"
	$scenarios += "crown_sc_04_support_01_flow"
	$scenarios += "crown_sc_05_support_01_flow"
	$scenarios += "crown_sc_05_support_02_flow"
    $crownRecovery = @{}
    foreach ($crownCase in @("crown_sc_01_support_01_flow", "crown_sc_05_support_02_flow", "crown_sc_06_flow", "crown_sc_07_support_01_flow", "crown_sc_07_support_02_flow", "crown_sc_07_support_04_flow", "crown_sc_07_support_05_flow", "crown_sc_07_support_06_flow", "crown_sc_07_support_08_flow")) {
        $crownRecovery[$crownCase] = $crownCase.Substring(0, $crownCase.Length - 5).ToUpper() + "_RECOVER"
    }
    $scenarios += @($crownRecovery.Keys | Sort-Object)
    $crownLegacyChain = @("crown_sc_07_support_05_flow", "crown_sc_07_support_06_flow", "crown_sc_07_support_08_flow")
    $scenarios += "crown_sc_07_support_09_flow"
	$scenarios += "batch_036_end_and_charge_flow"
	$scenarios += "batch_037_mode_upgrade_flow"
	$scenarios += "batch_038_switch_option_flow"
	$scenarios += "batch_039_created_actor_flow"
	$scenarios += "batch_040_successor_projection_flow"
	$scenarios += "batch_041_bond_equipment_flow"
	$scenarios += "batch_042_linked_projection_flow"
	$scenarios += "batch_043_container_curse_flow"
	$scenarios += "batch_044_parts_magic_flow"
	$scenarios += "batch_045_active_tether_flow"
	$scenarios += "batch_046_work_rescue_flow"
	$scenarios += "batch_047_form_equipment_chooser_flow"
	$scenarios += "batch_048_item_types_measurements_flow"
	$scenarios += "batch_049_owned_feature_sources_flow"
	$scenarios += "batch_050_playtest_fixes_flow"
	$scenarios += "batch_051_feat_acquisition_flow"
	$scenarios += "batch_052_hud_mode_controls_flow"
	$scenarios += "batch_053_legal_placement_flow"
	$scenarios += "batch_054_factory_choices_flow"
	$scenarios += "batch_055_created_commands_flow"
	$scenarios += "batch_056_created_initiative_flow"
	$scenarios += "created_actor_scheduling_flow"
	$scenarios += "shared_initiative_flow"
	$scenarios += "whole_damage_flow"
	$scenarios += "batch_057_mode_costs_flow"
	$scenarios += "batch_058_summon_lists_flow"
	$scenarios += "batch_059_corpse_limit_flow"
	$scenarios += "batch_060_command_cost_flow"
	$scenarios += "batch_061_summon_timing_flow"
	$scenarios += "batch_062_mode_costs_outside_flow"
	$scenarios += "batch_063_magic_action_cost_flow"
	$scenarios += "batch_064_mode_duration_flow"
	$scenarios += "batch_065_reaction_triggers_flow"
	$scenarios += "s121_exit_placement_flow"
	$scenarios += "perception_flow"
	$scenarios += "ordinary_action_flow"
	$scenarios += "insight_search_flow"
	$scenarios += "ready_action_flow"
	$scenarios += "world_search_flow"
	$scenarios += "room_spell_noise_flow"
	$scenarios += "condition_recovery_flow"
	$scenarios += "located_source_end_flow"
	$scenarios += "tether_group_flow"
	$scenarios += "containment_flow"
	$scenarios += "containment_harm_flow", "containment_release_flow"
	$scenarios += "projected_vessel_flow"
	$scenarios += "form_equipment_ground_flow"
	$scenarios += "item_form_return_flow"
	$scenarios += "item_lifecycle_controls_flow"
	$scenarios += "wave_three_foundations_flow", "owned_creature_lifecycle_flow", "batch_024_recovery_flow", "batch_024_spell_result_flow",
    "find_familiar_exploration_flow", "party_recovery_flow", "downed_area_damage_flow", "created_undead_flow", "room_created_actor_flow"
    # These reload probes consume the preceding flow's saved checkpoint. Keep
    # one isolated profile per pair and launch the probe in a fresh process.
    $scenarioReloads = [ordered]@{
		ashvale_reward_flow = "ashvale_reward_reload"
		ashvale_overworld_flow = "ashvale_overworld_reload"
		crown_condition_finish_flow = "crown_condition_finish_reload"
		condition_recovery_flow = "condition_recovery_reload"
		spatial_trigger_flow = "spatial_trigger_reload"
		world_search_flow = "world_search_reload"
		influence_flow = "influence_reload"
		ammunition_flow = "ammunition_reload"
		quantity_flow = "quantity_reload"
		quick_wins_flow = "quick_wins_reload"
        cast_lifetime_flow = "cast_lifetime_reload"
        batch_067_weapon_damage_choice_flow = "batch_067_weapon_damage_choice_reload"
        batch_068_exact_contents_flow = "batch_068_exact_contents_reload"
        batch_069_unknown_weight_flow = "batch_069_unknown_weight_reload"
        batch_070_attack_ac_upgrades_flow = "batch_070_attack_ac_upgrades_reload"
        batch_071_monster_max_hp_flow = "batch_071_monster_max_hp_reload"
        batch_072_last_charge_flow = "batch_072_last_charge_reload"
        batch_073_explicit_death_flow = "batch_073_explicit_death_reload"
        batch_074_work_site_flow = "batch_074_work_site_reload"
        batch_075_linked_removal_flow = "batch_075_linked_removal_reload"
        batch_079_max_hp_stacking_flow = "batch_079_max_hp_stacking_reload"
        batch_080_last_charge_text_flow = "batch_080_last_charge_text_reload"
        batch_081_declared_fallback_flow = "batch_081_declared_fallback_reload"
        batch_082_interruption_boundary_flow = "batch_082_interruption_boundary_reload"
        batch_086_find_steed_arrival_flow = "batch_086_find_steed_arrival_reload"
        class_proficiency_creation_flow = "class_proficiency_creation_reload"
        skilled_feat_creation_flow = "skilled_feat_creation_reload"
        background_creation_flow = "background_creation_reload"
        magic_initiate_flow = "magic_initiate_reload"
        crown_subclasses_flow = "crown_subclasses_reload"
        class_tool_items_flow = "class_tool_items_reload"
    }
    $scenarios += @($scenarioReloads.Keys)
    $scenarios += "class_skill_selection_flow"
    $scenarios += "batch_066_travel_placement_flow", "batch_076_footprint_terrain_flow", "batch_077_per_swing_choice_flow", "batch_078_declared_capacity_flow"
    $scenarios += "batch_085_cast_transform_flow", "batch_087_choice_routes_flow"
    $scenarios += "druidic_focus_cast_flow"
    $scenarios += "conversion_batch_003_flow"
    $scenarios += "conversion_batch_004_flow"
    $scenarios += "conversion_batch_005_flow"
    $scenarios += "conversion_batch_006_flow"
    $scenarios += "conversion_batch_007_flow"
    $scenarios += "conversion_batch_008_flow"
    $scenarios += "conversion_batch_009_flow"
    $scenarios += "subclass_batch2_flow"
    $scenarios = @($scenarios | Select-Object -Unique)
    if ($Scenario.Count -gt 0) {
        # Selecting a reload explicitly still prepares its own checkpoint.
        $Scenario = @($Scenario | ForEach-Object {
            $selected = $_
            $legacyIndex = [Array]::IndexOf($crownLegacyChain, $selected)
            if ($legacyIndex -gt 0) { $crownLegacyChain[0..($legacyIndex - 1)] }
            if ($selected -in @("class_skill_selection_flow_b", "class_skill_selection_reload")) { $selected = "class_skill_selection_flow" }
            $parent = @($scenarioReloads.Keys | Where-Object { $scenarioReloads[$_] -eq $selected })
            if ($parent.Count -gt 0) { $parent[0] } else { $selected }
        })
        foreach ($selectedScenario in $Scenario) {
            if ($scenarios -notcontains $selectedScenario) { Write-Error "Unknown integration scenario: $selectedScenario" }
        }
        $scenarios = @($Scenario | Select-Object -Unique)
    }
    foreach ($scenario in $scenarios) {
        if ($scenario -eq "normal_creation_matrix") {
            $previousMatrixProbe = $env:RUN_NORMAL_CREATION_MATRIX
            $env:RUN_NORMAL_CREATION_MATRIX = "1"
            try {
                if (-not (Invoke-GodotCase $scenario "res://scenes/main.tscn" "NORMAL CREATION MATRIX PASSED: 1, 2, 3, and 4 players" $scenarioTimeout)) { $failed = $true }
            } finally {
                $env:RUN_NORMAL_CREATION_MATRIX = $previousMatrixProbe
            }
        } else {
            $marker = "SCENARIO PASSED: $scenario"
            $caseProfile = Join-Path $logDirectory "$scenario.user-data"
            # Ashvale plays three full encounters with normal AI and scene timers.
            $caseTimeout = if ($scenario -in @("ashvale_reward_flow", "ashvale_overworld_flow") -and -not $env:SCENARIO_TIMEOUT_SECONDS) { 120 } else { $scenarioTimeout }
            if ($scenario -in $crownLegacyChain) { $caseProfile = Join-Path $logDirectory "crown_sc_07_legacy.user-data" }
            if (-not (Invoke-GodotCase $scenario "res://scenes/viewport_harness.tscn" $marker $caseTimeout @("--scenario=$scenario") -UserDataDirectory $caseProfile)) {
                $failed = $true
            } elseif ($crownRecovery.ContainsKey([string]$scenario)) {
                $recoveryVariable = $crownRecovery[[string]$scenario]
                $previousRecovery = [Environment]::GetEnvironmentVariable($recoveryVariable, "Process")
                try {
                    [Environment]::SetEnvironmentVariable($recoveryVariable, "1", "Process")
                    $recoveryMarker = $recoveryVariable.Replace("_RECOVER", "_FRESH_PROCESS_PASSED")
                    if (-not (Invoke-GodotCase -Name "${scenario}_fresh_process" -Scene "res://scenes/viewport_harness.tscn" -Marker $recoveryMarker -TimeoutSeconds $scenarioTimeout -ExtraArguments @("--scenario=$scenario") -UserDataDirectory $caseProfile)) { $failed = $true }
                } finally { [Environment]::SetEnvironmentVariable($recoveryVariable, $previousRecovery, "Process") }
            } elseif ($scenario -eq "class_skill_selection_flow") {
                # Both creation passes must share one disposable profile before recovery.
                $profile = Join-Path $logDirectory "$scenario.user-data"
                $passB = "class_skill_selection_flow_b"
                if (-not (Invoke-GodotCase -Name $passB -Scene "res://scenes/viewport_harness.tscn" -Marker "SCENARIO PASSED: $passB" -TimeoutSeconds $scenarioTimeout -ExtraArguments @("--scenario=$passB") -UserDataDirectory $profile)) {
                    $failed = $true
                } else {
                    $reload = "class_skill_selection_reload"
                    if (-not (Invoke-GodotCase -Name $reload -Scene "res://scenes/viewport_harness.tscn" -Marker "SCENARIO PASSED: $reload" -TimeoutSeconds $scenarioTimeout -ExtraArguments @("--scenario=$reload") -UserDataDirectory $profile)) { $failed = $true }
                }
            } elseif ($scenarioReloads.Contains([string]$scenario)) {
                $profile = Join-Path $logDirectory "$scenario.user-data"
                $reload = $scenarioReloads[[string]$scenario]
                if (-not (Invoke-GodotCase -Name $reload -Scene "res://scenes/viewport_harness.tscn" -Marker "SCENARIO PASSED: $reload" -TimeoutSeconds $caseTimeout -ExtraArguments @("--scenario=$reload") -UserDataDirectory $profile)) { $failed = $true }
            } elseif ($scenario -eq "conversion_batch_001_flow") {
                $profile = Join-Path $logDirectory "$scenario.user-data"
                $previousRecovery = $env:CONVERSION_BATCH_001_RECOVER
                try {
                    $env:CONVERSION_BATCH_001_RECOVER = "1"
                    if (-not (Invoke-GodotCase -Name "${scenario}_fresh_process" -Scene "res://scenes/viewport_harness.tscn" -Marker "SCENARIO PASSED: $scenario" -TimeoutSeconds $scenarioTimeout -ExtraArguments @("--scenario=$scenario") -UserDataDirectory $profile)) { $failed = $true }
                } finally { $env:CONVERSION_BATCH_001_RECOVER = $previousRecovery }
            } elseif ($scenario -eq "conversion_batch_002_flow") {
                $profile = Join-Path $logDirectory "$scenario.user-data"
                $previousRecovery = $env:CONVERSION_BATCH_002_RECOVER
                try {
                    foreach ($recoveryMode in @("party", "player_only")) {
                        $env:CONVERSION_BATCH_002_RECOVER = $recoveryMode
                        $recoveryMarker = "CONVERSION_BATCH_002_FRESH_PROCESS_$($recoveryMode.ToUpper())_PASSED"
                        if (-not (Invoke-GodotCase -Name "${scenario}_fresh_${recoveryMode}" -Scene "res://scenes/viewport_harness.tscn" -Marker $recoveryMarker -TimeoutSeconds $scenarioTimeout -ExtraArguments @("--scenario=$scenario") -UserDataDirectory $profile)) { $failed = $true }
                    }
                } finally { $env:CONVERSION_BATCH_002_RECOVER = $previousRecovery }
            } elseif ($scenario -eq "crown_sc_01_flow") {
                $profile = Join-Path $logDirectory "$scenario.user-data"
                $previousRecovery = $env:CROWN_SC_01_RECOVER
                try {
                    $env:CROWN_SC_01_RECOVER = "1"
                    if (-not (Invoke-GodotCase -Name "${scenario}_fresh_process" -Scene "res://scenes/viewport_harness.tscn" -Marker "CROWN_SC_01_FRESH_PROCESS_PASSED" -TimeoutSeconds $scenarioTimeout -ExtraArguments @("--scenario=$scenario") -UserDataDirectory $profile)) { $failed = $true }
                } finally { $env:CROWN_SC_01_RECOVER = $previousRecovery }
            } elseif ($scenario -eq "containment_release_flow") {
                $profile = Join-Path $logDirectory "$scenario.user-data"
                if (-not (Invoke-GodotCase -Name "${scenario}_fresh_process" -Scene "res://scenes/containment_release_recovery_probe.tscn" -Marker "CONTAINMENT RELEASE FRESH-PROCESS RECOVERY PASSED" -TimeoutSeconds $scenarioTimeout -UserDataDirectory $profile)) { $failed = $true }
            } elseif ($scenario -eq "containment_harm_flow") {
                $containmentHarmProfile = Join-Path $logDirectory "$scenario.user-data"
                if (-not (Invoke-GodotCase -Name "${scenario}_fresh_process" -Scene "res://scenes/containment_harm_recovery_probe.tscn" -Marker "CONTAINMENT HARM FRESH-PROCESS RECOVERY PASSED" -TimeoutSeconds $scenarioTimeout -UserDataDirectory $containmentHarmProfile)) { $failed = $true }
            } elseif ($scenario -eq "containment_flow") {
                $profile = Join-Path $logDirectory "$scenario.user-data"
                if (-not (Invoke-GodotCase -Name "${scenario}_fresh_process" -Scene "res://scenes/containment_recovery_probe.tscn" -Marker "CONTAINMENT FRESH-PROCESS RECOVERY PASSED" -TimeoutSeconds $scenarioTimeout -UserDataDirectory $profile)) { $failed = $true }
            } elseif ($scenario -eq "item_lifecycle_controls_flow") {
                $profile = Join-Path $logDirectory "$scenario.user-data"
                if (-not (Invoke-GodotCase -Name "${scenario}_fresh_process" -Scene "res://scenes/item_lifecycle_recovery_probe.tscn" -Marker "ITEM LIFECYCLE FRESH-PROCESS RECOVERY PASSED" -TimeoutSeconds $scenarioTimeout -UserDataDirectory $profile)) { $failed = $true }
            } elseif ($scenario -eq "projected_vessel_flow") {
                $profile = Join-Path $logDirectory "$scenario.user-data"
                if (-not (Invoke-GodotCase -Name "${scenario}_fresh_process" -Scene "res://scenes/projected_vessel_recovery_probe.tscn" -Marker "PROJECTED VESSEL FRESH-PROCESS RECOVERY PASSED" -TimeoutSeconds $scenarioTimeout -UserDataDirectory $profile)) { $failed = $true }
            } elseif ($scenario -eq "item_form_return_flow") {
                $profile = Join-Path $logDirectory "$scenario.user-data"
                if (-not (Invoke-GodotCase -Name "${scenario}_fresh_process" -Scene "res://scenes/item_form_return_recovery_probe.tscn" -Marker "ITEM FORM RETURN FRESH-PROCESS RECOVERY PASSED" -TimeoutSeconds $scenarioTimeout -UserDataDirectory $profile)) { $failed = $true }
            } elseif ($scenario -eq "form_equipment_ground_flow") {
                $profile = Join-Path $logDirectory "$scenario.user-data"
                if (-not (Invoke-GodotCase -Name "${scenario}_fresh_process" -Scene "res://scenes/form_equipment_ground_recovery_probe.tscn" -Marker "FORM EQUIPMENT GROUND FRESH-PROCESS RECOVERY PASSED" -TimeoutSeconds $scenarioTimeout -UserDataDirectory $profile)) { $failed = $true }
            } elseif ($scenario -eq "tether_group_flow") {
                $profile = Join-Path $logDirectory "$scenario.user-data"
                if (-not (Invoke-GodotCase -Name "${scenario}_fresh_process" -Scene "res://scenes/tether_group_recovery_probe.tscn" -Marker "TETHER GROUP FRESH-PROCESS RECOVERY PASSED" -TimeoutSeconds $scenarioTimeout -UserDataDirectory $profile)) { $failed = $true }
                if (-not (Invoke-GodotCase -Name "${scenario}_object_anchor_fresh_process" -Scene "res://scenes/tether_object_anchor_recovery_probe.tscn" -Marker "TETHER OBJECT ANCHOR FRESH-PROCESS RECOVERY PASSED" -TimeoutSeconds $scenarioTimeout -UserDataDirectory $profile)) { $failed = $true }
            } elseif ($scenario -eq "located_source_end_flow") {
                $profile = Join-Path $logDirectory "$scenario.user-data"
                if (-not (Invoke-GodotCase -Name "${scenario}_fresh_process" -Scene "res://scenes/located_source_end_recovery_probe.tscn" -Marker "LOCATED SOURCE END FRESH-PROCESS RECOVERY PASSED" -TimeoutSeconds $scenarioTimeout -UserDataDirectory $profile)) { $failed = $true }
            } elseif ($scenario -eq "room_created_actor_flow") {
                $profile = Join-Path $logDirectory "$scenario.user-data"
                $recoveryMarker = "ROOM CREATED ACTOR FRESH-PROCESS RECOVERY PASSED"
                if (-not (Invoke-GodotCase -Name "${scenario}_fresh_process" -Scene "res://scenes/room_created_actor_recovery_probe.tscn" -Marker $recoveryMarker -TimeoutSeconds $scenarioTimeout -UserDataDirectory $profile)) { $failed = $true }
            }
        }
    }
}
Write-Host ""
if ($failed) {
    Write-Host ">> Test logs retained at: $logDirectory"
    Write-Host ">> OVERALL: FAILED"
    exit 1
}
# Passing runs used to pile up thousands of folders (~3 MB each). Drop our own
# run folder on success; keep it if the caller chose the directory or asked.
if ($env:TEST_LOG_DIR -or $env:KEEP_TEST_LOGS) {
    Write-Host ">> Test logs retained at: $logDirectory"
} else {
    Remove-Item -LiteralPath $logDirectory -Recurse -Force -ErrorAction SilentlyContinue
    Write-Host ">> Passing run logs removed (set KEEP_TEST_LOGS=1 to keep them)."
}
Write-Host ">> OVERALL: REQUESTED TESTS PASSED"
exit 0
