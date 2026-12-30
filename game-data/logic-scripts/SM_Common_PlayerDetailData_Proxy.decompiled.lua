local CharacterTrainingModuleProxyBase = require("Module/CommonSubModule/SubModule_CharacterTraining/ModuleProxy/CharacterTrainingModuleProxyBase")
local SM_Common_PlayerDetailData_Proxy = {
  __metatable = false,
}
function SM_Common_PlayerDetailData_Proxy:__index(key)
  local value = SM_Common_PlayerDetailData_Proxy[key]
  if value == nil then
    local value_2 = CharacterTrainingModuleProxyBase[key]
    if value_2 == nil then
      local target_module = rawget(self, "_target_module")
      return target_module ~= nil and target_module[key] or nil
    end
    return value_2
  end
  return value
end
SM_Common_PlayerDetailData_Proxy.__newindex = CharacterTrainingModuleProxyBase.__newindex
function SM_Common_PlayerDetailData_Proxy.New(data_system)
  local target_module = data_system:GetOtherSubModule("PlayerDetailDataModule")
  if target_module == nil then
    _SP.Logger.LogError("SM_Common_PlayerDetailData_Proxy.New: PlayerDetailData module not found !")
    return nil
  end
  return setmetatable({_data_system = data_system, _target_module = target_module}, SM_Common_PlayerDetailData_Proxy)
end
function SM_Common_PlayerDetailData_Proxy:GetCharacterData(inst_id, data_source, try, override_source)
  if data_source == nil then
    if override_source == nil then
      local character_data = self._data_system:GetPresentationCharacterData(inst_id)
      if character_data == nil then
        return self._target_module:GetCharacterData(inst_id, data_source, try, override_source)
      end
      return character_data
    end
    return self._target_module:GetCharacterData(inst_id, data_source, try, override_source)
  end
  return self._target_module:GetCharacterData(inst_id, data_source, try, override_source)
end
function SM_Common_PlayerDetailData_Proxy:GetCharacterLevel(inst_id, data_source, override_source)
  local character_data = data_source == nil and override_source == nil and self._data_system:GetPresentationCharacterData(inst_id) or nil
  return character_data ~= nil and character_data.level or self._target_module:GetCharacterLevel(inst_id, data_source, override_source)
end
function SM_Common_PlayerDetailData_Proxy:GetCharacterBreakLevel(inst_id, data_source, override_source)
  local character_data = data_source == nil and override_source == nil and self._data_system:GetPresentationCharacterData(inst_id) or nil
  return character_data ~= nil and character_data.break_level or self._target_module:GetCharacterBreakLevel(inst_id, data_source, override_source)
end
function SM_Common_PlayerDetailData_Proxy:GetCharacterCurrentMaxLevel(inst_id)
  local character_data = self._data_system:GetPresentationCharacterData(inst_id)
  if character_data == nil then
    return self._target_module:GetCharacterCurrentMaxLevel(inst_id)
  end
  return self._target_module.CharacterDataClass.GetMaxLevelByBreakLevel(character_data.break_level)
end
function SM_Common_PlayerDetailData_Proxy:GetTalentNodeLevel(inst_id, node_id, data_source, override_source)
  local aggregate_data = data_source == nil and override_source == nil and self._data_system:GetPresentationOverrideAggregateData(inst_id) or nil
  local talent_data = aggregate_data ~= nil and aggregate_data.talent_data or nil
  local node_data = talent_data ~= nil and (talent_data.SkillNodeMap[node_id] or talent_data.AttributeNodeMap[node_id]) or nil
  return node_data ~= nil and node_data.Level or self._target_module:GetTalentNodeLevel(inst_id, node_id, data_source, override_source)
end
function SM_Common_PlayerDetailData_Proxy:GetTalentNodeSkillLevel(inst_id, node_id, data_source, override_source)
  local aggregate_data = data_source == nil and override_source == nil and self._data_system:GetPresentationOverrideAggregateData(inst_id) or nil
  local talent_data = aggregate_data ~= nil and aggregate_data.talent_data or nil
  local node_data = talent_data ~= nil and talent_data.SkillNodeMap[node_id] or nil
  if node_data == nil then
    return self._target_module:GetTalentNodeSkillLevel(inst_id, node_id, data_source, override_source)
  end
  local skill_level, skill_level_max = self._target_module:GetTalentNodeSkillLevelFromTable(talent_data.CharacterID, node_id, node_data.Level)
  if skill_level == nil then
    return self._target_module:GetTalentNodeSkillLevel(inst_id, node_id, data_source, override_source)
  end
  if skill_level_max == nil then
    return self._target_module:GetTalentNodeSkillLevel(inst_id, node_id, data_source, override_source)
  end
  return skill_level + node_data.ExtraLevel, skill_level_max + node_data.ExtraLevel
end
function SM_Common_PlayerDetailData_Proxy:GetCharacterSkillDataForBattle(inst_id, data_source, override_source)
  local aggregate_data = data_source == nil and override_source == nil and self._data_system:GetPresentationOverrideAggregateData(inst_id) or nil
  return aggregate_data ~= nil and aggregate_data.skill_data_list or self._target_module:GetCharacterSkillDataForBattle(inst_id, data_source, override_source)
end
function SM_Common_PlayerDetailData_Proxy:GetMotiveData(motive_unique_id)
  local aggregate_data = self._data_system:GetPresentationOverrideAggregateData(self._data_system:GetCurrentCharacterInstID())
  local motive_data = aggregate_data ~= nil and aggregate_data.motive_data or nil
  return motive_data ~= nil and motive_data.UniqueID == motive_unique_id and motive_data or self._target_module:GetMotiveData(motive_unique_id)
end
function SM_Common_PlayerDetailData_Proxy:GetCharacterMotiveData(inst_id, data_source, override_source)
  local aggregate_data = data_source == nil and override_source == nil and self._data_system:GetPresentationOverrideAggregateData(inst_id) or nil
  return aggregate_data ~= nil and aggregate_data.motive_data or self._target_module:GetCharacterMotiveData(inst_id, data_source, override_source)
end
function SM_Common_PlayerDetailData_Proxy:GetCharacterEquipmentData(inst_id, data_source, override_source)
  local aggregate_data = data_source == nil and override_source == nil and self._data_system:GetPresentationOverrideAggregateData(inst_id) or nil
  return aggregate_data ~= nil and aggregate_data.equipment_data or self._target_module:GetCharacterEquipmentData(inst_id, data_source, override_source)
end
function SM_Common_PlayerDetailData_Proxy:GetCharacterConstellationLevel(inst_id, data_source, override_source)
  local aggregate_data = data_source == nil and override_source == nil and self._data_system:GetPresentationOverrideAggregateData(inst_id) or nil
  local constellation_data = aggregate_data ~= nil and aggregate_data.constellation_data or nil
  return constellation_data ~= nil and constellation_data.level or self._target_module:GetCharacterConstellationLevel(inst_id, data_source, override_source)
end
function SM_Common_PlayerDetailData_Proxy:GetConstellationState(inst_id, point, data_source, override_source)
  local aggregate_data = data_source == nil and override_source == nil and self._data_system:GetPresentationOverrideAggregateData(inst_id) or nil
  local constellation_data = aggregate_data ~= nil and aggregate_data.constellation_data or nil
  if constellation_data == nil then
    return self._target_module:GetConstellationState(inst_id, point, data_source, override_source)
  end
  return point <= constellation_data.level and UE.EConstellationState.Activated or UE.EConstellationState.Deactivated
end
function SM_Common_PlayerDetailData_Proxy:GetCharacterOutsideAttributeDataMap(inst_id, data_source)
  local character_data = data_source == nil and self._data_system:GetPresentationCharacterData(inst_id) or nil
  return character_data ~= nil and character_data.attribute_data_map or self._target_module:GetCharacterOutsideAttributeDataMap(inst_id, data_source)
end
function SM_Common_PlayerDetailData_Proxy:GetCharacterOutsideAttributeValueMap(inst_id, data_source, out_attribute_value_map)
  local attribute_data_map = data_source == nil and self:GetCharacterOutsideAttributeDataMap(inst_id) or nil
  if attribute_data_map == nil then
    return self._target_module:GetCharacterOutsideAttributeValueMap(inst_id, data_source, out_attribute_value_map)
  end
  if not out_attribute_value_map then
    out_attribute_value_map = {}
  end
  for attr_enum, attribute_data in pairs(attribute_data_map) do
    out_attribute_value_map[attr_enum] = attribute_data:GetValue()
  end
  return out_attribute_value_map
end
function SM_Common_PlayerDetailData_Proxy:GetCharacterOutsideAttributeData(inst_id, attr_enum, data_source)
  local attribute_data_map = data_source == nil and self:GetCharacterOutsideAttributeDataMap(inst_id) or nil
  return attribute_data_map ~= nil and attribute_data_map[attr_enum] or self._target_module:GetCharacterOutsideAttributeData(inst_id, attr_enum, data_source)
end
function SM_Common_PlayerDetailData_Proxy:GetCharacterOutsideAttributeValue(inst_id, attr_enum, data_source)
  local attribute_data = data_source == nil and self:GetCharacterOutsideAttributeData(inst_id, attr_enum) or nil
  return attribute_data ~= nil and attribute_data:GetValue() or self._target_module:GetCharacterOutsideAttributeValue(inst_id, attr_enum, data_source)
end
function SM_Common_PlayerDetailData_Proxy:GetCharacterAttributes(inst_id_list, data_source, out_character_attribute_map)
  if data_source == nil then
    if not out_character_attribute_map then
      out_character_attribute_map = {}
    end
    for _k0, inst_id in ipairs(inst_id_list) do
      if inst_id ~= 0 then
        out_character_attribute_map[inst_id] = self:GetCharacterOutsideAttributeDataMap(inst_id) or {}
      end
    end
    return out_character_attribute_map
  end
  return self._target_module:GetCharacterAttributes(inst_id_list, data_source)
end
function SM_Common_PlayerDetailData_Proxy:GetCharacterShowAttributes(inst_id, data_source)
  local attribute_data_map = data_source == nil and self:GetCharacterOutsideAttributeDataMap(inst_id) or nil
  return attribute_data_map ~= nil and self._target_module:BuildCharacterAttributeDisplayDataFullList(attribute_data_map) or self._target_module:GetCharacterShowAttributes(inst_id, data_source)
end
return SM_Common_PlayerDetailData_Proxy