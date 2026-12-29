local s_BW_CO_CollectionUISystem = _SP.MakeClass(_SP.CommonDefine.LuaFilePath.SubModuleSystemBase)
local LogPrefixStr = "[CollectionObjSystem][UI]"
local SubModuleConfig = require("Module/MainModule_BigWorld/SM_BW_CollectionObject/SMC_BW_CollectionObject")
local Util = require("Module/MainModule_BigWorld/SM_BW_CollectionObject/ModuleSystem/lt_BW_CO_CollectionUtil")
local function IsEmptyIconValue(Value)
  return Value == nil and true or Value == "" and true or Value == 0
end
function s_BW_CO_CollectionUISystem:OnConstruct()
  self.SceneWidgetCompIDToServerID = {}
  self.ServerIDToSceneWidgetCompID = {}
  self.RedeemRewardUIHandler = nil
  self:Construct_MiniMap()
end
function s_BW_CO_CollectionUISystem:OnInitialize(WaitingList)
  self:Initialize_MiniMap()
end
function s_BW_CO_CollectionUISystem:OnClear(waitingList)
  self:ClearMiniMapTags()
  self.SceneWidgetCompIDToServerID = {}
  self.ServerIDToSceneWidgetCompID = {}
  self.RedeemRewardUIHandler = nil
end
function s_BW_CO_CollectionUISystem:OnUnInitialize()
  self:UnInitialize_MiniMap()
  self.SceneWidgetCompIDToServerID = {}
  self.ServerIDToSceneWidgetCompID = {}
  self.RedeemRewardUIHandler = nil
end
function s_BW_CO_CollectionUISystem:Construct_MiniMap()
  self.MiniMapTagData = {}
  self.MapModule = nil
  self.MapSystem = nil
  self.WorldRegionModule = nil
  self.WorldCollectionSystem = nil
  self.MapSetTagBindID = nil
  self.MapRemoveTagBindID = nil
end
function s_BW_CO_CollectionUISystem:Initialize_MiniMap()
  self.SystemIndex = UE.ESPLESystemType.CollectionObjectEditMode
  self.MapModule = self.ParentSubModule:GetOtherSubModule("MapSubModule")
  self.MapSystem = self.MapModule and self.MapModule.SubSystems.Map or nil
  self.WorldRegionModule = self.ParentSubModule.MainModule:GetSubModule("WorldRegionModule")
  self.WorldCollectionSystem = self:GetSubModuleOtherSystem("WorldCollectionSystem")
  if self.MapModule == nil then
    self:LogWarn("Initialize_MiniMap failed, map dependencies are not ready")
    return
  end
  if self.MapSystem == nil then
    self:LogWarn("Initialize_MiniMap failed, map dependencies are not ready")
    return
  end
  if self.WorldRegionModule == nil then
    self:LogWarn("Initialize_MiniMap failed, map dependencies are not ready")
    return
  end
  self.MapSetTagBindID = self.MapModule:RegisterSystemSetTagNotify(self.SystemIndex, self, self.OnSetMapTagNotify)
  self.MapRemoveTagBindID = self.MapModule:RegisterSystemRemoveTagNotify(self.SystemIndex, self, self.OnRemoveMapTagNotify)
end
function s_BW_CO_CollectionUISystem:UnInitialize_MiniMap()
  self:ClearMiniMapTags()
  if self.MapModule ~= nil then
    if self.MapSetTagBindID ~= nil then
      self.MapModule:UnRegisterSystemSetTagNotify(self.SystemIndex, self.MapSetTagBindID)
      self.MapSetTagBindID = nil
    end
  end
  if self.MapModule ~= nil then
    if self.MapRemoveTagBindID ~= nil then
      self.MapModule:UnRegisterSystemRemoveTagNotify(self.SystemIndex, self.MapRemoveTagBindID)
      self.MapRemoveTagBindID = nil
    end
  end
  self.MapModule = nil
  self.MapSystem = nil
  self.WorldRegionModule = nil
  self.WorldCollectionSystem = nil
end
function s_BW_CO_CollectionUISystem:GetMiniMapTagData(InCollectionID, bCheckStatus)
  if InCollectionID == nil then
    return nil
  end
  local WorldCollectionSystem = self.WorldCollectionSystem or self:GetSubModuleOtherSystem("WorldCollectionSystem")
  if WorldCollectionSystem == nil then
    return nil
  end
  self.WorldCollectionSystem = WorldCollectionSystem
  local StaticItemInfo = WorldCollectionSystem:GetStaticItemInfo(InCollectionID)
  if StaticItemInfo == nil then
    return nil
  end
  local WorldCollectObjTable, CollectionObjectTable, WorldData, CollectionConfig, CollectionObjectIconInfoTable, IconConfig, BlockID, WorldID, Location
  if bCheckStatus == false then
    WorldCollectObjTable = WorldCollectionSystem.WorldCollectObjTable
    CollectionObjectTable = WorldCollectionSystem.CollectionObjectTable
    if WorldCollectObjTable == nil then
      return nil
    end
    if CollectionObjectTable == nil then
      return nil
    end
    WorldData = WorldCollectObjTable[InCollectionID]
    if WorldData == nil then
      return nil
    end
    CollectionConfig = CollectionObjectTable[WorldData.TemplateID]
    if CollectionConfig == nil then
      return nil
    end
    if CollectionConfig.IconID == nil then
      return nil
    end
    CollectionObjectIconInfoTable = _SP.DataManager.DBConfig.TableType.C_CollectionObjectIconInfo
    IconConfig = _SP.DataManager:GetTableRowByID(CollectionObjectIconInfoTable, CollectionConfig.IconID)
    if IconConfig == nil then
      return nil
    end
    if IconConfig.TagType == nil then
      return nil
    end
    if IconConfig.MapIconID == nil then
      return nil
    end
    BlockID = WorldData.ClientBlockID
    WorldID = self.WorldRegionModule and self.WorldRegionModule:GetWorldID(BlockID) or nil
    if WorldID == nil then
      return nil
    end
    Location = StaticItemInfo.location
    if Location == nil then
      return nil
    end
    return {WorldID = WorldID, TagType = IconConfig.TagType, TagID = WorldData.ID, BlockID = BlockID, Location = Location, MapIconID = IconConfig.MapIconID}
  end
  if Util.IsCompletedStatus(StaticItemInfo.status) then
    return nil
  end
  WorldCollectObjTable = WorldCollectionSystem.WorldCollectObjTable
  CollectionObjectTable = WorldCollectionSystem.CollectionObjectTable
  if WorldCollectObjTable == nil then
    return nil
  end
  if CollectionObjectTable == nil then
    return nil
  end
  WorldData = WorldCollectObjTable[InCollectionID]
  if WorldData == nil then
    return nil
  end
  CollectionConfig = CollectionObjectTable[WorldData.TemplateID]
  if CollectionConfig == nil then
    return nil
  end
  if CollectionConfig.IconID == nil then
    return nil
  end
  CollectionObjectIconInfoTable = _SP.DataManager.DBConfig.TableType.C_CollectionObjectIconInfo
  IconConfig = _SP.DataManager:GetTableRowByID(CollectionObjectIconInfoTable, CollectionConfig.IconID)
  if IconConfig == nil then
    return nil
  end
  if IconConfig.TagType == nil then
    return nil
  end
  if IconConfig.MapIconID == nil then
    return nil
  end
  BlockID = WorldData.ClientBlockID
  WorldID = self.WorldRegionModule and self.WorldRegionModule:GetWorldID(BlockID) or nil
  if WorldID == nil then
    return nil
  end
  Location = StaticItemInfo.location
  if Location == nil then
    return nil
  end
  return {WorldID = WorldID, TagType = IconConfig.TagType, TagID = WorldData.ID, BlockID = BlockID, Location = Location, MapIconID = IconConfig.MapIconID}
end
function s_BW_CO_CollectionUISystem:SetCollectionObjectMapTag(InCollectionID)
  local TagData = self:GetMiniMapTagData(InCollectionID, true)
  if TagData == nil then
    return
  end
  if self.MapModule == nil then
    return
  end
  if self.MapSystem == nil then
    return
  end
  local Param = self.MapSystem:GetTagParam()
  Param.SystemIndex = self.SystemIndex
  Param.LocationX = TagData.Location.x
  Param.LocationY = TagData.Location.y
  Param.LocationZ = TagData.Location.z
  Param.SubRegionID = TagData.BlockID
  Param.IconID = TagData.MapIconID
  self.MapModule:SetTagData(TagData.WorldID, TagData.TagType, TagData.TagID, Param)
  self.MiniMapTagData[TagData.TagID] = {
    WorldID = TagData.WorldID,
    TagType = TagData.TagType,
  }
end
function s_BW_CO_CollectionUISystem:RemoveCollectionObjectMapTag(InCollectionID)
  local CachedTagData = self.MiniMapTagData[InCollectionID]
  local TagData = CachedTagData or self:GetMiniMapTagData(InCollectionID, false)
  if TagData ~= nil then
    if self.MapModule ~= nil then
      self.MapModule:RemoveTagData(TagData.WorldID, TagData.TagType, InCollectionID)
    end
  end
  self.MiniMapTagData[InCollectionID] = nil
end
function s_BW_CO_CollectionUISystem:ClearMiniMapTags()
  local CollectionIDs = {}
  for CollectionID, _v0 in pairs(self.MiniMapTagData) do
    table.insert(CollectionIDs, CollectionID)
  end
  for _k0, CollectionID_2 in ipairs(CollectionIDs) do
    self:RemoveCollectionObjectMapTag(CollectionID_2)
  end
  self.MiniMapTagData = {}
end
function s_BW_CO_CollectionUISystem:OnSetMapTagNotify(bSetAll, InstanceIDs)
  if bSetAll == false then
    for _k0, InstanceID in ipairs(InstanceIDs or {}) do
      self:SetCollectionObjectMapTag(InstanceID)
    end
    return
  end
end
function s_BW_CO_CollectionUISystem:OnRemoveMapTagNotify(InstanceIDs)
  for _k0, InstanceID in ipairs(InstanceIDs or {}) do
    self:RemoveCollectionObjectMapTag(InstanceID)
  end
end
function s_BW_CO_CollectionUISystem:GetCollectionSystem()
  return self:GetSubModuleOtherSystem("CollectionSystem")
end
function s_BW_CO_CollectionUISystem:TryOpenRedeemRewardUI(InCollectionObject)
  if InCollectionObject == nil then
    return false
  end
  if InCollectionObject.FromType == SubModuleConfig.EnmCollectionFromType.ECOLLECT_FROM_BATTLE then
    if InCollectionObject.FromID == nil then
      return false
    end
    local CollectionObjectTable = _SP.DataManager.DBConfig.TableType.P_CollectionTable
    local CollectionObjectConfig = _SP.DataManager:GetTableRowByID(CollectionObjectTable, InCollectionObject.TemplateID)
    if CollectionObjectConfig == nil then
      return false
    end
    if CollectionObjectConfig.StaminaCost == nil then
      return false
    end
    if CollectionObjectConfig.StaminaCost <= 0 then
      return false
    end
    self:OpenRedeemRewardUI(InCollectionObject, CollectionObjectConfig.StaminaCost, CollectionObjectConfig.StaminaType)
    return true
  end
  return false
end
function s_BW_CO_CollectionUISystem:RegisterSceneWidgetCompID(SceneWidgetCompID, ServerID)
  if SceneWidgetCompID ~= nil then
    if ServerID ~= nil then
      self.SceneWidgetCompIDToServerID[SceneWidgetCompID] = ServerID
      self.ServerIDToSceneWidgetCompID[ServerID] = SceneWidgetCompID
    end
  end
end
function s_BW_CO_CollectionUISystem:UnregisterSceneWidgetCompID(SceneWidgetCompID)
  if SceneWidgetCompID ~= nil then
    local ServerID = self.SceneWidgetCompIDToServerID[SceneWidgetCompID]
    self.SceneWidgetCompIDToServerID[SceneWidgetCompID] = nil
    if ServerID ~= nil then
      if self.ServerIDToSceneWidgetCompID[ServerID] == SceneWidgetCompID then
        self.ServerIDToSceneWidgetCompID[ServerID] = nil
      end
    end
  end
end
function s_BW_CO_CollectionUISystem:OnCollectionObjectCreated(CollectionObject, InteractingObjectInstanceID)
  if CollectionObject == nil then
    return
  end
  if CollectionObject.HasIcon then
    local CollectionObjectConfig = _SP.DataManager:GetTableRowByID(_SP.DataManager.DBConfig.TableType.P_CollectionTable, CollectionObject.TemplateID)
    if CollectionObjectConfig == nil then
      return
    end
    if CollectionObjectConfig.IconID == nil then
      return
    end
    local IconConfig = _SP.DataManager:GetTableRowByID(_SP.DataManager.DBConfig.TableType.C_CollectionObjectIconInfo, CollectionObjectConfig.IconID)
    if IconConfig == nil then
      return
    end
    local CollectionSystem, SceneWidgetSubModule, SceneWidgetCompID
    if IsEmptyIconValue(IconConfig.IconNameID) then
      if IsEmptyIconValue(IconConfig.IconFuncNameID) then
        if IsEmptyIconValue(IconConfig.IconPath) then
          return
        end
        CollectionSystem = self:GetCollectionSystem()
        if CollectionSystem == nil then
          return
        end
        if CollectionSystem.ParentSubModule == nil then
          return
        end
        SceneWidgetSubModule = CollectionSystem.ParentSubModule.MainModule:GetSubModule("SceneWidgetManager")
        if SceneWidgetSubModule == nil then
          self:LogError("[CreateSceneIcon]SceneWidgetManager is nil")
          return
        end
        SceneWidgetCompID = SceneWidgetSubModule:CreateSceneWidget(SubModuleConfig.SceneWidgetConfigID, UE.ESPActorType.e_at_Interacting, InteractingObjectInstanceID)
        if SceneWidgetCompID == nil then
          self:LogError(string.format("[CreateSceneIcon]CreateSceneWidget failed, ID:%d", CollectionObject.ServerID))
          return
        end
        self:RegisterSceneWidgetCompID(SceneWidgetCompID, CollectionObject.ServerID)
        return
      end
      CollectionSystem = self:GetCollectionSystem()
      if CollectionSystem == nil then
        return
      end
      if CollectionSystem.ParentSubModule == nil then
        return
      end
      SceneWidgetSubModule = CollectionSystem.ParentSubModule.MainModule:GetSubModule("SceneWidgetManager")
      if SceneWidgetSubModule == nil then
        self:LogError("[CreateSceneIcon]SceneWidgetManager is nil")
        return
      end
      SceneWidgetCompID = SceneWidgetSubModule:CreateSceneWidget(SubModuleConfig.SceneWidgetConfigID, UE.ESPActorType.e_at_Interacting, InteractingObjectInstanceID)
      if SceneWidgetCompID == nil then
        self:LogError(string.format("[CreateSceneIcon]CreateSceneWidget failed, ID:%d", CollectionObject.ServerID))
        return
      end
      self:RegisterSceneWidgetCompID(SceneWidgetCompID, CollectionObject.ServerID)
      return
    end
    CollectionSystem = self:GetCollectionSystem()
    if CollectionSystem == nil then
      return
    end
    if CollectionSystem.ParentSubModule == nil then
      return
    end
    SceneWidgetSubModule = CollectionSystem.ParentSubModule.MainModule:GetSubModule("SceneWidgetManager")
    if SceneWidgetSubModule == nil then
      self:LogError("[CreateSceneIcon]SceneWidgetManager is nil")
      return
    end
    SceneWidgetCompID = SceneWidgetSubModule:CreateSceneWidget(SubModuleConfig.SceneWidgetConfigID, UE.ESPActorType.e_at_Interacting, InteractingObjectInstanceID)
    if SceneWidgetCompID == nil then
      self:LogError(string.format("[CreateSceneIcon]CreateSceneWidget failed, ID:%d", CollectionObject.ServerID))
      return
    end
    self:RegisterSceneWidgetCompID(SceneWidgetCompID, CollectionObject.ServerID)
    return
  end
end
function s_BW_CO_CollectionUISystem:OnCollectionObjectDestroyed(CollectionObject)
  if CollectionObject == nil then
    return
  end
  local SceneWidgetCompID = self.ServerIDToSceneWidgetCompID[CollectionObject.ServerID]
  if SceneWidgetCompID == nil then
    return
  end
  local CollectionSystem = self:GetCollectionSystem()
  if CollectionSystem ~= nil then
    if CollectionSystem.ParentSubModule ~= nil then
      local SceneWidgetSubModule = CollectionSystem.ParentSubModule.MainModule:GetSubModule("SceneWidgetManager")
      if SceneWidgetSubModule ~= nil then
        SceneWidgetSubModule:RequestDestroySceneWidget(SceneWidgetCompID)
      end
    end
  end
  self:UnregisterSceneWidgetCompID(SceneWidgetCompID)
end
function s_BW_CO_CollectionUISystem:GetObjectHandleByWidgetCompID(SceneWidgetCompID)
  local ServerID = self.SceneWidgetCompIDToServerID[SceneWidgetCompID]
  if ServerID == nil then
    return nil
  end
  local CollectionSystem = self:GetCollectionSystem()
  local instance = CollectionSystem:GetCollectionObjByUUID(ServerID)
  if instance == nil then
    return nil
  end
  if instance.InteractingObjectHandle == nil then
    return nil
  end
  return instance.InteractingObjectHandle
end
function s_BW_CO_CollectionUISystem:GetIconInfoByComponentID(SceneWidgetCompID)
  local ServerID = self.SceneWidgetCompIDToServerID[SceneWidgetCompID]
  if ServerID == nil then
    return nil
  end
  local CollectionSystem = self:GetCollectionSystem()
  local instance = CollectionSystem:GetCollectionObjByUUID(ServerID)
  if instance == nil then
    return nil
  end
  local CollectionObjectTable = _SP.DataManager.DBConfig.TableType.P_CollectionTable
  local CollectionObjectConfig = _SP.DataManager:GetTableRowByID(CollectionObjectTable, instance.TemplateID)
  if CollectionObjectConfig == nil then
    return nil
  end
  local CollectionObjectIconInfoTable = _SP.DataManager.DBConfig.TableType.C_CollectionObjectIconInfo
  local CollectionObjectIconConfig = _SP.DataManager:GetTableRowByID(CollectionObjectIconInfoTable, CollectionObjectConfig.IconID)
  if CollectionObjectIconConfig == nil then
    return nil
  end
  return {IconType = CollectionObjectIconConfig.ID, IconPath = CollectionObjectIconConfig.IconPath, IconNameID = CollectionObjectIconConfig.IconNameID, IconFuncNameID = CollectionObjectIconConfig.IconFuncNameID, IconOffset = CollectionObjectIconConfig.IconOffset}
end
function s_BW_CO_CollectionUISystem:OpenRedeemRewardUI(InCollectionObject, InStaminaCost, InStaminaType)
  if InCollectionObject then
    if InStaminaCost then
      if not InStaminaType then
        InStaminaType = _SP.DataManager.DataEnumTypeConfig.StaminaType.Common
      end
      if InCollectionObject.FromID then
        local RewardShow = {}
        local CollectionObjectTable = _SP.DataManager.DBConfig.TableType.P_CollectionTable
        local CollectionObjectConfig = _SP.DataManager:GetTableRowByID(CollectionObjectTable, InCollectionObject.TemplateID)
        if CollectionObjectConfig ~= nil then
          if CollectionObjectConfig.DropID ~= nil then
            for _k1, DropID in pairs(CollectionObjectConfig.DropID) do
              local DropRewardShow = _SP.UIManager.UIFunctionLibrary:GetDropRewardShow(DropID) or {}
              for _k0, RewardData in pairs(DropRewardShow) do
                local ItemData = _SP.SPUtil.split(RewardData, "=")
                local ItemID = tonumber(ItemData[1])
                local ItemCount = tonumber(ItemData[2])
                if ItemID ~= nil then
                  if ItemCount ~= nil then
                    RewardShow[ItemID] = (RewardShow[ItemID] or 0) + ItemCount
                  end
                end
              end
            end
          end
        end
        local CollectionSystem = self:GetCollectionSystem()
        local Args = {
          ExchangeRewardTransID = 1020000014,
          TitleTransID = 1020000011,
          DescTransID = SubModuleConfig.RedeemDescTransID[InStaminaType] or SubModuleConfig.RedeemDescTransID[_SP.DataManager.DataEnumTypeConfig.StaminaType.Common],
          CancelTransID = 1020000013,
          StaminaType = InStaminaType,
          CostStaminaNum = InStaminaCost,
          DontExitWhenClickCancelButton = true,
          RewardList = {},
        }
        for ItemID_2, ItemCount_2 in pairs(RewardShow) do
          Args.RewardList[#Args.RewardList + 1] = {
            item_id = ItemID_2,
            item_amount = ItemCount_2,
          }
        end
        function Args.OnConfirmExchangeDelegate(Rate)
          _SP.Logger.Log("s_BW_CO_CollectionUISystem:OpenRedeemRewardUI - Confirm Redeem Reward")
          if CollectionSystem == nil then
            self:LogWarn("s_BW_CO_CollectionUISystem:OpenRedeemRewardUI - CollectionSystem is nil")
            return
          end
          CollectionSystem:Send_CS_COLLECTION_OPERATE_Req(InCollectionObject)
        end
        function Args.OnCancelExchangeDelegate()
          _SP.Logger.Log("s_BW_CO_CollectionUISystem:OpenRedeemRewardUI - Cancel Redeem Reward")
          self:ShowExposeAwardGiveUpPopup(InCollectionObject)
        end
        function Args.OnCloseExchangeDelegate()
          _SP.Logger.Log("s_BW_CO_CollectionUISystem:OpenRedeemRewardUI - Close Redeem Reward")
          InCollectionObject:ResetOnOperateFailed()
        end
        self.RedeemRewardUIHandler = _SP.SystemFunctionController:SwitchMutexGroup("RedeemRewardUI", _SP.SystemFunctionController.Config.SwitchReason.SystemLogic, "RedeemRewardUI", Args, false)
        return
      end
      self:Log("s_BW_CO_CollectionUISystem:OpenRedeemRewardUI - InCollectionObject.FromID is nil")
      return
    end
    self:LogWarn("s_BW_CO_CollectionUISystem:OpenRedeemRewardUI - InStaminaCost is nil")
    return
  end
  self:LogWarn("s_BW_CO_CollectionUISystem:OpenRedeemRewardUI - InCollectionObject is nil")
end
function s_BW_CO_CollectionUISystem:ShowExposeAwardGiveUpPopup(InCollectionObject)
  local PopupModule = self:GetOtherSubModule("Popup")
  if PopupModule == nil then
    return
  end
  local Popup = PopupModule:GetSubModuleSystem("PopupSystem")
  local args = {
    title = _SP.MultiLanguageManager:GetLanguageTransData(1000100014),
    content = _SP.MultiLanguageManager:GetLanguageTransData(1020000016),
    dates = InCollectionObject,
    confirmCallBack = self.CancelPopupOnConfirmClick,
    cancelCallBack = self.CancelPopupOnClickCancel,
    luaObject = self,
  }
  if Popup ~= nil then
    Popup:OnOpenDialog(args)
  end
end
function s_BW_CO_CollectionUISystem:CancelPopupOnConfirmClick(InCollectionObject)
  if self.RedeemRewardUIHandler then
    if InCollectionObject then
      if InCollectionObject.ServerID then
        self:CancelAndDeleteCollection(InCollectionObject.ServerID)
      end
    end
    self.RedeemRewardUIHandler:OnSystemExit()
    self.RedeemRewardUIHandler = nil
  end
end
function s_BW_CO_CollectionUISystem:CancelPopupOnClickCancel(InCollectionObject)
end
function s_BW_CO_CollectionUISystem:CancelAndDeleteCollection(InCollectionUUID)
  local CollectionSystem = self:GetCollectionSystem()
  local CollectionObject = CollectionSystem:GetCollectionObjByUUID(InCollectionUUID)
  if CollectionObject == nil then
    self:LogError(string.format("CancelAndDeleteCollection Error Not Find Object %s", tostring(InCollectionUUID)))
    return
  end
  self:Log(string.format("CancelAndDeleteCollection uuid : %s templateID : %s", tostring(InCollectionUUID), tostring(CollectionObject.TemplateID)))
  CollectionObject.Delegate_OnEnterOperateState:UnBind()
  CollectionObject:OnSimulationCompleted()
end
function s_BW_CO_CollectionUISystem:Log(LogString)
  _SP.Logger.LogWithGFrameNumber(LogPrefixStr .. " " .. LogString)
end
function s_BW_CO_CollectionUISystem:LogWarn(LogString)
  _SP.Logger.LogWarn(LogPrefixStr .. " " .. LogString)
end
function s_BW_CO_CollectionUISystem:LogError(LogString)
  _SP.Logger.LogError(LogPrefixStr .. " " .. LogString)
end
return s_BW_CO_CollectionUISystem