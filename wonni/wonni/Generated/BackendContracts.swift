// This file was generated from JSON Schema using quicktype, do not modify it directly.
// To parse the JSON, add this file to your project and do:
//
//   let backendContracts = try BackendContracts(json)

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

import Foundation

/// Generated from functions/contracts/. Do not edit by hand.
// MARK: - BackendContracts
struct BackendContracts: Codable, Sendable {
    let adjustQuantityAndCascadeRequest: AdjustQuantityAndCascadeRequest?
    let adjustQuantityAndCascadeResponse: AdjustQuantityAndCascadeResponse?
    let aliexpressCreateRestockOrderRequest: AliexpressCreateRestockOrderRequest?
    let aliexpressCreateRestockOrderResponse: AliexpressCreateRestockOrderResponse?
    let applyCrossPostRulesRequest: ApplyCrossPostRulesRequest?
    let applyCrossPostRulesResponse: ApplyCrossPostRulesResponse?
    let backgroundScope: BackgroundScope?
    let bulkDraftsFromTextRequest: BulkDraftsFromTextRequest?
    let bulkDraftsFromTextResponse: BulkDraftsFromTextResponse?
    let commitError: CommitError?
    let commitListingProposalsRequest: CommitListingProposalsRequest?
    let commitListingProposalsResponse: CommitListingProposalsResponse?
    let decrementAndCascadeRequest: DecrementAndCascadeRequest?
    let decrementAndCascadeResponse: DecrementAndCascadeResponse?
    let deleteProductEverywhereRequest: DeleteProductEverywhereRequest?
    let deleteProductEverywhereResponse: DeleteProductEverywhereResponse?
    let detectMercariPullSyncDiffRequest: DetectMercariPullSyncDiffRequest?
    let detectMercariPullSyncDiffResponse: DetectMercariPullSyncDiffResponse?
    let draftPhotoCandidateDetailRequest: DraftPhotoCandidateDetailRequest?
    let draftPhotoCandidateDetailResponse: DraftPhotoCandidateDetailResponse?
    let draftPhotoCandidatesRequest: DraftPhotoCandidatesRequest?
    let draftPhotoCandidatesResponse: DraftPhotoCandidatesResponse?
    let draftProposal: DraftProposal?
    let ebayApplyDriftRequest: EbayApplyDriftRequest?
    let ebayApplyDriftResponse: EbayApplyDriftResponse?
    let ebayCheckDriftRequest: EbayCheckDriftRequest?
    let ebayCheckDriftResponse: EbayCheckDriftResponse?
    let ebayCreateListingRequest: EbayCreateListingRequest?
    let ebayCreateListingResponse: EbayCreateListingResponse?
    let ebayDeleteListingRequest: EbayDeleteListingRequest?
    let ebayDeleteListingResponse: EbayDeleteListingResponse?
    let ebayGetListingRequest: EbayGetListingRequest?
    let ebayGetListingResponse: EbayGetListingResponse?
    let ebayImportListingRequest: EbayImportListingRequest?
    let ebayImportListingResponse: EbayImportListingResponse?
    let ebayUpdateListingRequest: EbayUpdateListingRequest?
    let ebayUpdateListingResponse: EbayUpdateListingResponse?
    let ebayVariantGroup: EbayVariantGroup?
    let enrichListingRequest: EnrichListingRequest?
    let enrichListingResponse: EnrichListingResponse?
    let etsyCheckShopSetupRequest: EtsyCheckShopSetupRequest?
    let etsyCheckShopSetupResponse: EtsyCheckShopSetupResponse?
    let etsyCreateListingRequest: EtsyCreateListingRequest?
    let etsyCreateListingResponse: EtsyCreateListingResponse?
    let etsyDeleteListingRequest: EtsyDeleteListingRequest?
    let etsyDeleteListingResponse: EtsyDeleteListingResponse?
    let etsyImportPullSyncRequest: EtsyImportPullSyncRequest?
    let etsyImportPullSyncResponse: EtsyImportPullSyncResponse?
    let etsyPullSyncRequest: EtsyPullSyncRequest?
    let etsyPullSyncResponse: EtsyPullSyncResponse?
    let etsyUpdateListingRequest: EtsyUpdateListingRequest?
    let etsyUpdateListingResponse: EtsyUpdateListingResponse?
    let facebookListingStateRequest: FacebookListingStateRequest?
    let facebookListingStateResponse: FacebookListingStateResponse?
    let generateListingPhotoRequest: GenerateListingPhotoRequest?
    let generateListingPhotoResponse: GenerateListingPhotoResponse?
    let getEtsyCategoriesRequest: GetEtsyCategoriesRequest?
    let getEtsyCategoriesResponse: GetEtsyCategoriesResponse?
    let getEtsyReturnPoliciesRequest: GetEtsyReturnPoliciesRequest?
    let getEtsyReturnPoliciesResponse: GetEtsyReturnPoliciesResponse?
    let getEtsyShippingProfilesRequest: GetEtsyShippingProfilesRequest?
    let getEtsyShippingProfilesResponse: GetEtsyShippingProfilesResponse?
    let getOrderTakeHomeRequest: GetOrderTakeHomeRequest?
    let getOrderTakeHomeResponse: GetOrderTakeHomeResponse?
    let getTiktokCategoriesRequest: [String: JSONAny]?
    let getTiktokCategoriesResponse: GetTiktokCategoriesResponse?
    let importMercariPullSyncRequest: ImportMercariPullSyncRequest?
    let importMercariPullSyncResponse: ImportMercariPullSyncResponse?
    let listingFields: ListingFields?
    let listMercariSaleInboxRequest: [String: JSONAny]?
    let listMercariSaleInboxResponse: ListMercariSaleInboxResponse?
    let listWeverseOrderTasksRequest: ListWeverseOrderTasksRequest?
    let listWeverseOrderTasksResponse: ListWeverseOrderTasksResponse?
    let markPurchaseOrderReceivedRequest: MarkPurchaseOrderReceivedRequest?
    let markPurchaseOrderReceivedResponse: MarkPurchaseOrderReceivedResponse?
    let markSoldOutAndCascadeRequest: MarkSoldOutAndCascadeRequest?
    let markSoldOutAndCascadeResponse: MarkSoldOutAndCascadeResponse?
    let mercariBatchResult: MercariBatchResult?
    let mercariBatchRow: MercariBatchRow?
    let mercariListingStateRequest: MercariListingStateRequest?
    let mercariListingStateResponse: MercariListingStateResponse?
    let mercariReviewRow: MercariReviewRow?
    let mercariScrapeItem: MercariScrapeItem?
    let option: Option?
    let pendingItem: PendingItem?
    let photoCandidate: PhotoCandidate?
    let photoSwap: PhotoSwap?
    let platformOutcome: PlatformOutcome?
    let platformOutcomeState: PlatformOutcomeState?
    let postToWonniRequest: PostToWonniRequest?
    let postToWonniResponse: PostToWonniResponse?
    let productDoc: ProductDoc?
    let productUpdateRequest: ProductUpdateRequest?
    let productUpdateResponse: ProductUpdateResponse?
    let pushEbayQuantityUpdateRequest: PushEbayQuantityUpdateRequest?
    let pushEbayQuantityUpdateResponse: PushEbayQuantityUpdateResponse?
    let pushProductEditsRequest: PushProductEditsRequest?
    let pushProductEditsResponse: PushProductEditsResponse?
    let reassignSaleStageRequest: ReassignSaleStageRequest?
    let reassignSaleStageResponse: ReassignSaleStageResponse?
    let recordMercariSalesBatchRequest: RecordMercariSalesBatchRequest?
    let recordMercariSalesBatchResponse: RecordMercariSalesBatchResponse?
    let recordSaleRequest: RecordSaleRequest?
    let recordSaleResponse: RecordSaleResponse?
    let recordWeverseOrderPlacedRequest: RecordWeverseOrderPlacedRequest?
    let recordWeverseOrderPlacedResponse: RecordWeverseOrderPlacedResponse?
    let removePhotoBackgroundRequest: RemovePhotoBackgroundRequest?
    let removePhotoBackgroundResponse: RemovePhotoBackgroundResponse?
    let removeProductBackgroundsRequest: RemoveProductBackgroundsRequest?
    let removeProductBackgroundsResponse: RemoveProductBackgroundsResponse?
    let restockAndCascadeRequest: RestockAndCascadeRequest?
    let restockAndCascadeResponse: RestockAndCascadeResponse?
    let reviewMercariSalesRequest: ReviewMercariSalesRequest?
    let reviewMercariSalesResponse: ReviewMercariSalesResponse?
    let saleCarrier: SaleCarrier?
    let saleDoc: SaleDoc?
    let setMercariSalesDiscardedRequest: SetMercariSalesDiscardedRequest?
    let setMercariSalesDiscardedResponse: SetMercariSalesDiscardedResponse?
    let sourceProduct: SourceProduct?
    let startPostJobRequest: StartPostJobRequest?
    let startPostJobResponse: StartPostJobResponse?
    let suggestEtsyCategoryRequest: SuggestEtsyCategoryRequest?
    let suggestEtsyCategoryResponse: SuggestEtsyCategoryResponse?
    let syncPurchaseOrdersRequest: [String: JSONAny]?
    let syncPurchaseOrdersResponse: SyncPurchaseOrdersResponse?
    let syncSalesPlatformError: SyncSalesPlatformError?
    let syncSalesRequest: SyncSalesRequest?
    let syncSalesResponse: SyncSalesResponse?
    let textToListingsRequest: TextToListingsRequest?
    let textToListingsResponse: TextToListingsResponse?
    let tiktokCreateListingRequest: TiktokCreateListingRequest?
    let tiktokCreateListingResponse: TiktokCreateListingResponse?
    let tiktokDeleteListingRequest: TiktokDeleteListingRequest?
    let tiktokDeleteListingResponse: TiktokDeleteListingResponse?
    let tiktokMarkShippedRequest: TiktokMarkShippedRequest?
    let tiktokMarkShippedResponse: TiktokMarkShippedResponse?
    let tiktokShippingProvidersRequest: TiktokShippingProvidersRequest?
    let tiktokShippingProvidersResponse: TiktokShippingProvidersResponse?
    let tiktokSuggestCategoryRequest: TiktokSuggestCategoryRequest?
    let tiktokSuggestCategoryResponse: TiktokSuggestCategoryResponse?
    let undoMercariAutoImportRequest: UndoMercariAutoImportRequest?
    let undoMercariAutoImportResponse: UndoMercariAutoImportResponse?
    let updateMercariListingStatusRequest: UpdateMercariListingStatusRequest?
    let updateMercariListingStatusResponse: UpdateMercariListingStatusResponse?
    let updateSaleStagesRequest: UpdateSaleStagesRequest?
    let updateSaleStagesResponse: UpdateSaleStagesResponse?
    let updateSaleStatusRequest: UpdateSaleStatusRequest?
    let updateSaleStatusResponse: UpdateSaleStatusResponse?
    let variant: VariantClass?
    let weverseOrderTaskWithId: WeverseOrderTaskWithId?

    enum CodingKeys: String, CodingKey {
        case adjustQuantityAndCascadeRequest = "AdjustQuantityAndCascadeRequest"
        case adjustQuantityAndCascadeResponse = "AdjustQuantityAndCascadeResponse"
        case aliexpressCreateRestockOrderRequest = "AliexpressCreateRestockOrderRequest"
        case aliexpressCreateRestockOrderResponse = "AliexpressCreateRestockOrderResponse"
        case applyCrossPostRulesRequest = "ApplyCrossPostRulesRequest"
        case applyCrossPostRulesResponse = "ApplyCrossPostRulesResponse"
        case backgroundScope = "BackgroundScope"
        case bulkDraftsFromTextRequest = "BulkDraftsFromTextRequest"
        case bulkDraftsFromTextResponse = "BulkDraftsFromTextResponse"
        case commitError = "CommitError"
        case commitListingProposalsRequest = "CommitListingProposalsRequest"
        case commitListingProposalsResponse = "CommitListingProposalsResponse"
        case decrementAndCascadeRequest = "DecrementAndCascadeRequest"
        case decrementAndCascadeResponse = "DecrementAndCascadeResponse"
        case deleteProductEverywhereRequest = "DeleteProductEverywhereRequest"
        case deleteProductEverywhereResponse = "DeleteProductEverywhereResponse"
        case detectMercariPullSyncDiffRequest = "DetectMercariPullSyncDiffRequest"
        case detectMercariPullSyncDiffResponse = "DetectMercariPullSyncDiffResponse"
        case draftPhotoCandidateDetailRequest = "DraftPhotoCandidateDetailRequest"
        case draftPhotoCandidateDetailResponse = "DraftPhotoCandidateDetailResponse"
        case draftPhotoCandidatesRequest = "DraftPhotoCandidatesRequest"
        case draftPhotoCandidatesResponse = "DraftPhotoCandidatesResponse"
        case draftProposal = "DraftProposal"
        case ebayApplyDriftRequest = "EbayApplyDriftRequest"
        case ebayApplyDriftResponse = "EbayApplyDriftResponse"
        case ebayCheckDriftRequest = "EbayCheckDriftRequest"
        case ebayCheckDriftResponse = "EbayCheckDriftResponse"
        case ebayCreateListingRequest = "EbayCreateListingRequest"
        case ebayCreateListingResponse = "EbayCreateListingResponse"
        case ebayDeleteListingRequest = "EbayDeleteListingRequest"
        case ebayDeleteListingResponse = "EbayDeleteListingResponse"
        case ebayGetListingRequest = "EbayGetListingRequest"
        case ebayGetListingResponse = "EbayGetListingResponse"
        case ebayImportListingRequest = "EbayImportListingRequest"
        case ebayImportListingResponse = "EbayImportListingResponse"
        case ebayUpdateListingRequest = "EbayUpdateListingRequest"
        case ebayUpdateListingResponse = "EbayUpdateListingResponse"
        case ebayVariantGroup = "EbayVariantGroup"
        case enrichListingRequest = "EnrichListingRequest"
        case enrichListingResponse = "EnrichListingResponse"
        case etsyCheckShopSetupRequest = "EtsyCheckShopSetupRequest"
        case etsyCheckShopSetupResponse = "EtsyCheckShopSetupResponse"
        case etsyCreateListingRequest = "EtsyCreateListingRequest"
        case etsyCreateListingResponse = "EtsyCreateListingResponse"
        case etsyDeleteListingRequest = "EtsyDeleteListingRequest"
        case etsyDeleteListingResponse = "EtsyDeleteListingResponse"
        case etsyImportPullSyncRequest = "EtsyImportPullSyncRequest"
        case etsyImportPullSyncResponse = "EtsyImportPullSyncResponse"
        case etsyPullSyncRequest = "EtsyPullSyncRequest"
        case etsyPullSyncResponse = "EtsyPullSyncResponse"
        case etsyUpdateListingRequest = "EtsyUpdateListingRequest"
        case etsyUpdateListingResponse = "EtsyUpdateListingResponse"
        case facebookListingStateRequest = "FacebookListingStateRequest"
        case facebookListingStateResponse = "FacebookListingStateResponse"
        case generateListingPhotoRequest = "GenerateListingPhotoRequest"
        case generateListingPhotoResponse = "GenerateListingPhotoResponse"
        case getEtsyCategoriesRequest = "GetEtsyCategoriesRequest"
        case getEtsyCategoriesResponse = "GetEtsyCategoriesResponse"
        case getEtsyReturnPoliciesRequest = "GetEtsyReturnPoliciesRequest"
        case getEtsyReturnPoliciesResponse = "GetEtsyReturnPoliciesResponse"
        case getEtsyShippingProfilesRequest = "GetEtsyShippingProfilesRequest"
        case getEtsyShippingProfilesResponse = "GetEtsyShippingProfilesResponse"
        case getOrderTakeHomeRequest = "GetOrderTakeHomeRequest"
        case getOrderTakeHomeResponse = "GetOrderTakeHomeResponse"
        case getTiktokCategoriesRequest = "GetTiktokCategoriesRequest"
        case getTiktokCategoriesResponse = "GetTiktokCategoriesResponse"
        case importMercariPullSyncRequest = "ImportMercariPullSyncRequest"
        case importMercariPullSyncResponse = "ImportMercariPullSyncResponse"
        case listingFields = "ListingFields"
        case listMercariSaleInboxRequest = "ListMercariSaleInboxRequest"
        case listMercariSaleInboxResponse = "ListMercariSaleInboxResponse"
        case listWeverseOrderTasksRequest = "ListWeverseOrderTasksRequest"
        case listWeverseOrderTasksResponse = "ListWeverseOrderTasksResponse"
        case markPurchaseOrderReceivedRequest = "MarkPurchaseOrderReceivedRequest"
        case markPurchaseOrderReceivedResponse = "MarkPurchaseOrderReceivedResponse"
        case markSoldOutAndCascadeRequest = "MarkSoldOutAndCascadeRequest"
        case markSoldOutAndCascadeResponse = "MarkSoldOutAndCascadeResponse"
        case mercariBatchResult = "MercariBatchResult"
        case mercariBatchRow = "MercariBatchRow"
        case mercariListingStateRequest = "MercariListingStateRequest"
        case mercariListingStateResponse = "MercariListingStateResponse"
        case mercariReviewRow = "MercariReviewRow"
        case mercariScrapeItem = "MercariScrapeItem"
        case option = "Option"
        case pendingItem = "PendingItem"
        case photoCandidate = "PhotoCandidate"
        case photoSwap = "PhotoSwap"
        case platformOutcome = "PlatformOutcome"
        case platformOutcomeState = "PlatformOutcomeState"
        case postToWonniRequest = "PostToWonniRequest"
        case postToWonniResponse = "PostToWonniResponse"
        case productDoc = "ProductDoc"
        case productUpdateRequest = "ProductUpdateRequest"
        case productUpdateResponse = "ProductUpdateResponse"
        case pushEbayQuantityUpdateRequest = "PushEbayQuantityUpdateRequest"
        case pushEbayQuantityUpdateResponse = "PushEbayQuantityUpdateResponse"
        case pushProductEditsRequest = "PushProductEditsRequest"
        case pushProductEditsResponse = "PushProductEditsResponse"
        case reassignSaleStageRequest = "ReassignSaleStageRequest"
        case reassignSaleStageResponse = "ReassignSaleStageResponse"
        case recordMercariSalesBatchRequest = "RecordMercariSalesBatchRequest"
        case recordMercariSalesBatchResponse = "RecordMercariSalesBatchResponse"
        case recordSaleRequest = "RecordSaleRequest"
        case recordSaleResponse = "RecordSaleResponse"
        case recordWeverseOrderPlacedRequest = "RecordWeverseOrderPlacedRequest"
        case recordWeverseOrderPlacedResponse = "RecordWeverseOrderPlacedResponse"
        case removePhotoBackgroundRequest = "RemovePhotoBackgroundRequest"
        case removePhotoBackgroundResponse = "RemovePhotoBackgroundResponse"
        case removeProductBackgroundsRequest = "RemoveProductBackgroundsRequest"
        case removeProductBackgroundsResponse = "RemoveProductBackgroundsResponse"
        case restockAndCascadeRequest = "RestockAndCascadeRequest"
        case restockAndCascadeResponse = "RestockAndCascadeResponse"
        case reviewMercariSalesRequest = "ReviewMercariSalesRequest"
        case reviewMercariSalesResponse = "ReviewMercariSalesResponse"
        case saleCarrier = "SaleCarrier"
        case saleDoc = "SaleDoc"
        case setMercariSalesDiscardedRequest = "SetMercariSalesDiscardedRequest"
        case setMercariSalesDiscardedResponse = "SetMercariSalesDiscardedResponse"
        case sourceProduct = "SourceProduct"
        case startPostJobRequest = "StartPostJobRequest"
        case startPostJobResponse = "StartPostJobResponse"
        case suggestEtsyCategoryRequest = "SuggestEtsyCategoryRequest"
        case suggestEtsyCategoryResponse = "SuggestEtsyCategoryResponse"
        case syncPurchaseOrdersRequest = "SyncPurchaseOrdersRequest"
        case syncPurchaseOrdersResponse = "SyncPurchaseOrdersResponse"
        case syncSalesPlatformError = "SyncSalesPlatformError"
        case syncSalesRequest = "SyncSalesRequest"
        case syncSalesResponse = "SyncSalesResponse"
        case textToListingsRequest = "TextToListingsRequest"
        case textToListingsResponse = "TextToListingsResponse"
        case tiktokCreateListingRequest = "TiktokCreateListingRequest"
        case tiktokCreateListingResponse = "TiktokCreateListingResponse"
        case tiktokDeleteListingRequest = "TiktokDeleteListingRequest"
        case tiktokDeleteListingResponse = "TiktokDeleteListingResponse"
        case tiktokMarkShippedRequest = "TiktokMarkShippedRequest"
        case tiktokMarkShippedResponse = "TiktokMarkShippedResponse"
        case tiktokShippingProvidersRequest = "TiktokShippingProvidersRequest"
        case tiktokShippingProvidersResponse = "TiktokShippingProvidersResponse"
        case tiktokSuggestCategoryRequest = "TiktokSuggestCategoryRequest"
        case tiktokSuggestCategoryResponse = "TiktokSuggestCategoryResponse"
        case undoMercariAutoImportRequest = "UndoMercariAutoImportRequest"
        case undoMercariAutoImportResponse = "UndoMercariAutoImportResponse"
        case updateMercariListingStatusRequest = "UpdateMercariListingStatusRequest"
        case updateMercariListingStatusResponse = "UpdateMercariListingStatusResponse"
        case updateSaleStagesRequest = "UpdateSaleStagesRequest"
        case updateSaleStagesResponse = "UpdateSaleStagesResponse"
        case updateSaleStatusRequest = "UpdateSaleStatusRequest"
        case updateSaleStatusResponse = "UpdateSaleStatusResponse"
        case variant = "Variant"
        case weverseOrderTaskWithId = "WeverseOrderTaskWithId"
    }
}

// MARK: BackendContracts convenience initializers and mutators

extension BackendContracts {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(BackendContracts.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        adjustQuantityAndCascadeRequest: AdjustQuantityAndCascadeRequest?? = nil,
        adjustQuantityAndCascadeResponse: AdjustQuantityAndCascadeResponse?? = nil,
        aliexpressCreateRestockOrderRequest: AliexpressCreateRestockOrderRequest?? = nil,
        aliexpressCreateRestockOrderResponse: AliexpressCreateRestockOrderResponse?? = nil,
        applyCrossPostRulesRequest: ApplyCrossPostRulesRequest?? = nil,
        applyCrossPostRulesResponse: ApplyCrossPostRulesResponse?? = nil,
        backgroundScope: BackgroundScope?? = nil,
        bulkDraftsFromTextRequest: BulkDraftsFromTextRequest?? = nil,
        bulkDraftsFromTextResponse: BulkDraftsFromTextResponse?? = nil,
        commitError: CommitError?? = nil,
        commitListingProposalsRequest: CommitListingProposalsRequest?? = nil,
        commitListingProposalsResponse: CommitListingProposalsResponse?? = nil,
        decrementAndCascadeRequest: DecrementAndCascadeRequest?? = nil,
        decrementAndCascadeResponse: DecrementAndCascadeResponse?? = nil,
        deleteProductEverywhereRequest: DeleteProductEverywhereRequest?? = nil,
        deleteProductEverywhereResponse: DeleteProductEverywhereResponse?? = nil,
        detectMercariPullSyncDiffRequest: DetectMercariPullSyncDiffRequest?? = nil,
        detectMercariPullSyncDiffResponse: DetectMercariPullSyncDiffResponse?? = nil,
        draftPhotoCandidateDetailRequest: DraftPhotoCandidateDetailRequest?? = nil,
        draftPhotoCandidateDetailResponse: DraftPhotoCandidateDetailResponse?? = nil,
        draftPhotoCandidatesRequest: DraftPhotoCandidatesRequest?? = nil,
        draftPhotoCandidatesResponse: DraftPhotoCandidatesResponse?? = nil,
        draftProposal: DraftProposal?? = nil,
        ebayApplyDriftRequest: EbayApplyDriftRequest?? = nil,
        ebayApplyDriftResponse: EbayApplyDriftResponse?? = nil,
        ebayCheckDriftRequest: EbayCheckDriftRequest?? = nil,
        ebayCheckDriftResponse: EbayCheckDriftResponse?? = nil,
        ebayCreateListingRequest: EbayCreateListingRequest?? = nil,
        ebayCreateListingResponse: EbayCreateListingResponse?? = nil,
        ebayDeleteListingRequest: EbayDeleteListingRequest?? = nil,
        ebayDeleteListingResponse: EbayDeleteListingResponse?? = nil,
        ebayGetListingRequest: EbayGetListingRequest?? = nil,
        ebayGetListingResponse: EbayGetListingResponse?? = nil,
        ebayImportListingRequest: EbayImportListingRequest?? = nil,
        ebayImportListingResponse: EbayImportListingResponse?? = nil,
        ebayUpdateListingRequest: EbayUpdateListingRequest?? = nil,
        ebayUpdateListingResponse: EbayUpdateListingResponse?? = nil,
        ebayVariantGroup: EbayVariantGroup?? = nil,
        enrichListingRequest: EnrichListingRequest?? = nil,
        enrichListingResponse: EnrichListingResponse?? = nil,
        etsyCheckShopSetupRequest: EtsyCheckShopSetupRequest?? = nil,
        etsyCheckShopSetupResponse: EtsyCheckShopSetupResponse?? = nil,
        etsyCreateListingRequest: EtsyCreateListingRequest?? = nil,
        etsyCreateListingResponse: EtsyCreateListingResponse?? = nil,
        etsyDeleteListingRequest: EtsyDeleteListingRequest?? = nil,
        etsyDeleteListingResponse: EtsyDeleteListingResponse?? = nil,
        etsyImportPullSyncRequest: EtsyImportPullSyncRequest?? = nil,
        etsyImportPullSyncResponse: EtsyImportPullSyncResponse?? = nil,
        etsyPullSyncRequest: EtsyPullSyncRequest?? = nil,
        etsyPullSyncResponse: EtsyPullSyncResponse?? = nil,
        etsyUpdateListingRequest: EtsyUpdateListingRequest?? = nil,
        etsyUpdateListingResponse: EtsyUpdateListingResponse?? = nil,
        facebookListingStateRequest: FacebookListingStateRequest?? = nil,
        facebookListingStateResponse: FacebookListingStateResponse?? = nil,
        generateListingPhotoRequest: GenerateListingPhotoRequest?? = nil,
        generateListingPhotoResponse: GenerateListingPhotoResponse?? = nil,
        getEtsyCategoriesRequest: GetEtsyCategoriesRequest?? = nil,
        getEtsyCategoriesResponse: GetEtsyCategoriesResponse?? = nil,
        getEtsyReturnPoliciesRequest: GetEtsyReturnPoliciesRequest?? = nil,
        getEtsyReturnPoliciesResponse: GetEtsyReturnPoliciesResponse?? = nil,
        getEtsyShippingProfilesRequest: GetEtsyShippingProfilesRequest?? = nil,
        getEtsyShippingProfilesResponse: GetEtsyShippingProfilesResponse?? = nil,
        getOrderTakeHomeRequest: GetOrderTakeHomeRequest?? = nil,
        getOrderTakeHomeResponse: GetOrderTakeHomeResponse?? = nil,
        getTiktokCategoriesRequest: [String: JSONAny]?? = nil,
        getTiktokCategoriesResponse: GetTiktokCategoriesResponse?? = nil,
        importMercariPullSyncRequest: ImportMercariPullSyncRequest?? = nil,
        importMercariPullSyncResponse: ImportMercariPullSyncResponse?? = nil,
        listingFields: ListingFields?? = nil,
        listMercariSaleInboxRequest: [String: JSONAny]?? = nil,
        listMercariSaleInboxResponse: ListMercariSaleInboxResponse?? = nil,
        listWeverseOrderTasksRequest: ListWeverseOrderTasksRequest?? = nil,
        listWeverseOrderTasksResponse: ListWeverseOrderTasksResponse?? = nil,
        markPurchaseOrderReceivedRequest: MarkPurchaseOrderReceivedRequest?? = nil,
        markPurchaseOrderReceivedResponse: MarkPurchaseOrderReceivedResponse?? = nil,
        markSoldOutAndCascadeRequest: MarkSoldOutAndCascadeRequest?? = nil,
        markSoldOutAndCascadeResponse: MarkSoldOutAndCascadeResponse?? = nil,
        mercariBatchResult: MercariBatchResult?? = nil,
        mercariBatchRow: MercariBatchRow?? = nil,
        mercariListingStateRequest: MercariListingStateRequest?? = nil,
        mercariListingStateResponse: MercariListingStateResponse?? = nil,
        mercariReviewRow: MercariReviewRow?? = nil,
        mercariScrapeItem: MercariScrapeItem?? = nil,
        option: Option?? = nil,
        pendingItem: PendingItem?? = nil,
        photoCandidate: PhotoCandidate?? = nil,
        photoSwap: PhotoSwap?? = nil,
        platformOutcome: PlatformOutcome?? = nil,
        platformOutcomeState: PlatformOutcomeState?? = nil,
        postToWonniRequest: PostToWonniRequest?? = nil,
        postToWonniResponse: PostToWonniResponse?? = nil,
        productDoc: ProductDoc?? = nil,
        productUpdateRequest: ProductUpdateRequest?? = nil,
        productUpdateResponse: ProductUpdateResponse?? = nil,
        pushEbayQuantityUpdateRequest: PushEbayQuantityUpdateRequest?? = nil,
        pushEbayQuantityUpdateResponse: PushEbayQuantityUpdateResponse?? = nil,
        pushProductEditsRequest: PushProductEditsRequest?? = nil,
        pushProductEditsResponse: PushProductEditsResponse?? = nil,
        reassignSaleStageRequest: ReassignSaleStageRequest?? = nil,
        reassignSaleStageResponse: ReassignSaleStageResponse?? = nil,
        recordMercariSalesBatchRequest: RecordMercariSalesBatchRequest?? = nil,
        recordMercariSalesBatchResponse: RecordMercariSalesBatchResponse?? = nil,
        recordSaleRequest: RecordSaleRequest?? = nil,
        recordSaleResponse: RecordSaleResponse?? = nil,
        recordWeverseOrderPlacedRequest: RecordWeverseOrderPlacedRequest?? = nil,
        recordWeverseOrderPlacedResponse: RecordWeverseOrderPlacedResponse?? = nil,
        removePhotoBackgroundRequest: RemovePhotoBackgroundRequest?? = nil,
        removePhotoBackgroundResponse: RemovePhotoBackgroundResponse?? = nil,
        removeProductBackgroundsRequest: RemoveProductBackgroundsRequest?? = nil,
        removeProductBackgroundsResponse: RemoveProductBackgroundsResponse?? = nil,
        restockAndCascadeRequest: RestockAndCascadeRequest?? = nil,
        restockAndCascadeResponse: RestockAndCascadeResponse?? = nil,
        reviewMercariSalesRequest: ReviewMercariSalesRequest?? = nil,
        reviewMercariSalesResponse: ReviewMercariSalesResponse?? = nil,
        saleCarrier: SaleCarrier?? = nil,
        saleDoc: SaleDoc?? = nil,
        setMercariSalesDiscardedRequest: SetMercariSalesDiscardedRequest?? = nil,
        setMercariSalesDiscardedResponse: SetMercariSalesDiscardedResponse?? = nil,
        sourceProduct: SourceProduct?? = nil,
        startPostJobRequest: StartPostJobRequest?? = nil,
        startPostJobResponse: StartPostJobResponse?? = nil,
        suggestEtsyCategoryRequest: SuggestEtsyCategoryRequest?? = nil,
        suggestEtsyCategoryResponse: SuggestEtsyCategoryResponse?? = nil,
        syncPurchaseOrdersRequest: [String: JSONAny]?? = nil,
        syncPurchaseOrdersResponse: SyncPurchaseOrdersResponse?? = nil,
        syncSalesPlatformError: SyncSalesPlatformError?? = nil,
        syncSalesRequest: SyncSalesRequest?? = nil,
        syncSalesResponse: SyncSalesResponse?? = nil,
        textToListingsRequest: TextToListingsRequest?? = nil,
        textToListingsResponse: TextToListingsResponse?? = nil,
        tiktokCreateListingRequest: TiktokCreateListingRequest?? = nil,
        tiktokCreateListingResponse: TiktokCreateListingResponse?? = nil,
        tiktokDeleteListingRequest: TiktokDeleteListingRequest?? = nil,
        tiktokDeleteListingResponse: TiktokDeleteListingResponse?? = nil,
        tiktokMarkShippedRequest: TiktokMarkShippedRequest?? = nil,
        tiktokMarkShippedResponse: TiktokMarkShippedResponse?? = nil,
        tiktokShippingProvidersRequest: TiktokShippingProvidersRequest?? = nil,
        tiktokShippingProvidersResponse: TiktokShippingProvidersResponse?? = nil,
        tiktokSuggestCategoryRequest: TiktokSuggestCategoryRequest?? = nil,
        tiktokSuggestCategoryResponse: TiktokSuggestCategoryResponse?? = nil,
        undoMercariAutoImportRequest: UndoMercariAutoImportRequest?? = nil,
        undoMercariAutoImportResponse: UndoMercariAutoImportResponse?? = nil,
        updateMercariListingStatusRequest: UpdateMercariListingStatusRequest?? = nil,
        updateMercariListingStatusResponse: UpdateMercariListingStatusResponse?? = nil,
        updateSaleStagesRequest: UpdateSaleStagesRequest?? = nil,
        updateSaleStagesResponse: UpdateSaleStagesResponse?? = nil,
        updateSaleStatusRequest: UpdateSaleStatusRequest?? = nil,
        updateSaleStatusResponse: UpdateSaleStatusResponse?? = nil,
        variant: VariantClass?? = nil,
        weverseOrderTaskWithId: WeverseOrderTaskWithId?? = nil
    ) -> BackendContracts {
        return BackendContracts(
            adjustQuantityAndCascadeRequest: adjustQuantityAndCascadeRequest ?? self.adjustQuantityAndCascadeRequest,
            adjustQuantityAndCascadeResponse: adjustQuantityAndCascadeResponse ?? self.adjustQuantityAndCascadeResponse,
            aliexpressCreateRestockOrderRequest: aliexpressCreateRestockOrderRequest ?? self.aliexpressCreateRestockOrderRequest,
            aliexpressCreateRestockOrderResponse: aliexpressCreateRestockOrderResponse ?? self.aliexpressCreateRestockOrderResponse,
            applyCrossPostRulesRequest: applyCrossPostRulesRequest ?? self.applyCrossPostRulesRequest,
            applyCrossPostRulesResponse: applyCrossPostRulesResponse ?? self.applyCrossPostRulesResponse,
            backgroundScope: backgroundScope ?? self.backgroundScope,
            bulkDraftsFromTextRequest: bulkDraftsFromTextRequest ?? self.bulkDraftsFromTextRequest,
            bulkDraftsFromTextResponse: bulkDraftsFromTextResponse ?? self.bulkDraftsFromTextResponse,
            commitError: commitError ?? self.commitError,
            commitListingProposalsRequest: commitListingProposalsRequest ?? self.commitListingProposalsRequest,
            commitListingProposalsResponse: commitListingProposalsResponse ?? self.commitListingProposalsResponse,
            decrementAndCascadeRequest: decrementAndCascadeRequest ?? self.decrementAndCascadeRequest,
            decrementAndCascadeResponse: decrementAndCascadeResponse ?? self.decrementAndCascadeResponse,
            deleteProductEverywhereRequest: deleteProductEverywhereRequest ?? self.deleteProductEverywhereRequest,
            deleteProductEverywhereResponse: deleteProductEverywhereResponse ?? self.deleteProductEverywhereResponse,
            detectMercariPullSyncDiffRequest: detectMercariPullSyncDiffRequest ?? self.detectMercariPullSyncDiffRequest,
            detectMercariPullSyncDiffResponse: detectMercariPullSyncDiffResponse ?? self.detectMercariPullSyncDiffResponse,
            draftPhotoCandidateDetailRequest: draftPhotoCandidateDetailRequest ?? self.draftPhotoCandidateDetailRequest,
            draftPhotoCandidateDetailResponse: draftPhotoCandidateDetailResponse ?? self.draftPhotoCandidateDetailResponse,
            draftPhotoCandidatesRequest: draftPhotoCandidatesRequest ?? self.draftPhotoCandidatesRequest,
            draftPhotoCandidatesResponse: draftPhotoCandidatesResponse ?? self.draftPhotoCandidatesResponse,
            draftProposal: draftProposal ?? self.draftProposal,
            ebayApplyDriftRequest: ebayApplyDriftRequest ?? self.ebayApplyDriftRequest,
            ebayApplyDriftResponse: ebayApplyDriftResponse ?? self.ebayApplyDriftResponse,
            ebayCheckDriftRequest: ebayCheckDriftRequest ?? self.ebayCheckDriftRequest,
            ebayCheckDriftResponse: ebayCheckDriftResponse ?? self.ebayCheckDriftResponse,
            ebayCreateListingRequest: ebayCreateListingRequest ?? self.ebayCreateListingRequest,
            ebayCreateListingResponse: ebayCreateListingResponse ?? self.ebayCreateListingResponse,
            ebayDeleteListingRequest: ebayDeleteListingRequest ?? self.ebayDeleteListingRequest,
            ebayDeleteListingResponse: ebayDeleteListingResponse ?? self.ebayDeleteListingResponse,
            ebayGetListingRequest: ebayGetListingRequest ?? self.ebayGetListingRequest,
            ebayGetListingResponse: ebayGetListingResponse ?? self.ebayGetListingResponse,
            ebayImportListingRequest: ebayImportListingRequest ?? self.ebayImportListingRequest,
            ebayImportListingResponse: ebayImportListingResponse ?? self.ebayImportListingResponse,
            ebayUpdateListingRequest: ebayUpdateListingRequest ?? self.ebayUpdateListingRequest,
            ebayUpdateListingResponse: ebayUpdateListingResponse ?? self.ebayUpdateListingResponse,
            ebayVariantGroup: ebayVariantGroup ?? self.ebayVariantGroup,
            enrichListingRequest: enrichListingRequest ?? self.enrichListingRequest,
            enrichListingResponse: enrichListingResponse ?? self.enrichListingResponse,
            etsyCheckShopSetupRequest: etsyCheckShopSetupRequest ?? self.etsyCheckShopSetupRequest,
            etsyCheckShopSetupResponse: etsyCheckShopSetupResponse ?? self.etsyCheckShopSetupResponse,
            etsyCreateListingRequest: etsyCreateListingRequest ?? self.etsyCreateListingRequest,
            etsyCreateListingResponse: etsyCreateListingResponse ?? self.etsyCreateListingResponse,
            etsyDeleteListingRequest: etsyDeleteListingRequest ?? self.etsyDeleteListingRequest,
            etsyDeleteListingResponse: etsyDeleteListingResponse ?? self.etsyDeleteListingResponse,
            etsyImportPullSyncRequest: etsyImportPullSyncRequest ?? self.etsyImportPullSyncRequest,
            etsyImportPullSyncResponse: etsyImportPullSyncResponse ?? self.etsyImportPullSyncResponse,
            etsyPullSyncRequest: etsyPullSyncRequest ?? self.etsyPullSyncRequest,
            etsyPullSyncResponse: etsyPullSyncResponse ?? self.etsyPullSyncResponse,
            etsyUpdateListingRequest: etsyUpdateListingRequest ?? self.etsyUpdateListingRequest,
            etsyUpdateListingResponse: etsyUpdateListingResponse ?? self.etsyUpdateListingResponse,
            facebookListingStateRequest: facebookListingStateRequest ?? self.facebookListingStateRequest,
            facebookListingStateResponse: facebookListingStateResponse ?? self.facebookListingStateResponse,
            generateListingPhotoRequest: generateListingPhotoRequest ?? self.generateListingPhotoRequest,
            generateListingPhotoResponse: generateListingPhotoResponse ?? self.generateListingPhotoResponse,
            getEtsyCategoriesRequest: getEtsyCategoriesRequest ?? self.getEtsyCategoriesRequest,
            getEtsyCategoriesResponse: getEtsyCategoriesResponse ?? self.getEtsyCategoriesResponse,
            getEtsyReturnPoliciesRequest: getEtsyReturnPoliciesRequest ?? self.getEtsyReturnPoliciesRequest,
            getEtsyReturnPoliciesResponse: getEtsyReturnPoliciesResponse ?? self.getEtsyReturnPoliciesResponse,
            getEtsyShippingProfilesRequest: getEtsyShippingProfilesRequest ?? self.getEtsyShippingProfilesRequest,
            getEtsyShippingProfilesResponse: getEtsyShippingProfilesResponse ?? self.getEtsyShippingProfilesResponse,
            getOrderTakeHomeRequest: getOrderTakeHomeRequest ?? self.getOrderTakeHomeRequest,
            getOrderTakeHomeResponse: getOrderTakeHomeResponse ?? self.getOrderTakeHomeResponse,
            getTiktokCategoriesRequest: getTiktokCategoriesRequest ?? self.getTiktokCategoriesRequest,
            getTiktokCategoriesResponse: getTiktokCategoriesResponse ?? self.getTiktokCategoriesResponse,
            importMercariPullSyncRequest: importMercariPullSyncRequest ?? self.importMercariPullSyncRequest,
            importMercariPullSyncResponse: importMercariPullSyncResponse ?? self.importMercariPullSyncResponse,
            listingFields: listingFields ?? self.listingFields,
            listMercariSaleInboxRequest: listMercariSaleInboxRequest ?? self.listMercariSaleInboxRequest,
            listMercariSaleInboxResponse: listMercariSaleInboxResponse ?? self.listMercariSaleInboxResponse,
            listWeverseOrderTasksRequest: listWeverseOrderTasksRequest ?? self.listWeverseOrderTasksRequest,
            listWeverseOrderTasksResponse: listWeverseOrderTasksResponse ?? self.listWeverseOrderTasksResponse,
            markPurchaseOrderReceivedRequest: markPurchaseOrderReceivedRequest ?? self.markPurchaseOrderReceivedRequest,
            markPurchaseOrderReceivedResponse: markPurchaseOrderReceivedResponse ?? self.markPurchaseOrderReceivedResponse,
            markSoldOutAndCascadeRequest: markSoldOutAndCascadeRequest ?? self.markSoldOutAndCascadeRequest,
            markSoldOutAndCascadeResponse: markSoldOutAndCascadeResponse ?? self.markSoldOutAndCascadeResponse,
            mercariBatchResult: mercariBatchResult ?? self.mercariBatchResult,
            mercariBatchRow: mercariBatchRow ?? self.mercariBatchRow,
            mercariListingStateRequest: mercariListingStateRequest ?? self.mercariListingStateRequest,
            mercariListingStateResponse: mercariListingStateResponse ?? self.mercariListingStateResponse,
            mercariReviewRow: mercariReviewRow ?? self.mercariReviewRow,
            mercariScrapeItem: mercariScrapeItem ?? self.mercariScrapeItem,
            option: option ?? self.option,
            pendingItem: pendingItem ?? self.pendingItem,
            photoCandidate: photoCandidate ?? self.photoCandidate,
            photoSwap: photoSwap ?? self.photoSwap,
            platformOutcome: platformOutcome ?? self.platformOutcome,
            platformOutcomeState: platformOutcomeState ?? self.platformOutcomeState,
            postToWonniRequest: postToWonniRequest ?? self.postToWonniRequest,
            postToWonniResponse: postToWonniResponse ?? self.postToWonniResponse,
            productDoc: productDoc ?? self.productDoc,
            productUpdateRequest: productUpdateRequest ?? self.productUpdateRequest,
            productUpdateResponse: productUpdateResponse ?? self.productUpdateResponse,
            pushEbayQuantityUpdateRequest: pushEbayQuantityUpdateRequest ?? self.pushEbayQuantityUpdateRequest,
            pushEbayQuantityUpdateResponse: pushEbayQuantityUpdateResponse ?? self.pushEbayQuantityUpdateResponse,
            pushProductEditsRequest: pushProductEditsRequest ?? self.pushProductEditsRequest,
            pushProductEditsResponse: pushProductEditsResponse ?? self.pushProductEditsResponse,
            reassignSaleStageRequest: reassignSaleStageRequest ?? self.reassignSaleStageRequest,
            reassignSaleStageResponse: reassignSaleStageResponse ?? self.reassignSaleStageResponse,
            recordMercariSalesBatchRequest: recordMercariSalesBatchRequest ?? self.recordMercariSalesBatchRequest,
            recordMercariSalesBatchResponse: recordMercariSalesBatchResponse ?? self.recordMercariSalesBatchResponse,
            recordSaleRequest: recordSaleRequest ?? self.recordSaleRequest,
            recordSaleResponse: recordSaleResponse ?? self.recordSaleResponse,
            recordWeverseOrderPlacedRequest: recordWeverseOrderPlacedRequest ?? self.recordWeverseOrderPlacedRequest,
            recordWeverseOrderPlacedResponse: recordWeverseOrderPlacedResponse ?? self.recordWeverseOrderPlacedResponse,
            removePhotoBackgroundRequest: removePhotoBackgroundRequest ?? self.removePhotoBackgroundRequest,
            removePhotoBackgroundResponse: removePhotoBackgroundResponse ?? self.removePhotoBackgroundResponse,
            removeProductBackgroundsRequest: removeProductBackgroundsRequest ?? self.removeProductBackgroundsRequest,
            removeProductBackgroundsResponse: removeProductBackgroundsResponse ?? self.removeProductBackgroundsResponse,
            restockAndCascadeRequest: restockAndCascadeRequest ?? self.restockAndCascadeRequest,
            restockAndCascadeResponse: restockAndCascadeResponse ?? self.restockAndCascadeResponse,
            reviewMercariSalesRequest: reviewMercariSalesRequest ?? self.reviewMercariSalesRequest,
            reviewMercariSalesResponse: reviewMercariSalesResponse ?? self.reviewMercariSalesResponse,
            saleCarrier: saleCarrier ?? self.saleCarrier,
            saleDoc: saleDoc ?? self.saleDoc,
            setMercariSalesDiscardedRequest: setMercariSalesDiscardedRequest ?? self.setMercariSalesDiscardedRequest,
            setMercariSalesDiscardedResponse: setMercariSalesDiscardedResponse ?? self.setMercariSalesDiscardedResponse,
            sourceProduct: sourceProduct ?? self.sourceProduct,
            startPostJobRequest: startPostJobRequest ?? self.startPostJobRequest,
            startPostJobResponse: startPostJobResponse ?? self.startPostJobResponse,
            suggestEtsyCategoryRequest: suggestEtsyCategoryRequest ?? self.suggestEtsyCategoryRequest,
            suggestEtsyCategoryResponse: suggestEtsyCategoryResponse ?? self.suggestEtsyCategoryResponse,
            syncPurchaseOrdersRequest: syncPurchaseOrdersRequest ?? self.syncPurchaseOrdersRequest,
            syncPurchaseOrdersResponse: syncPurchaseOrdersResponse ?? self.syncPurchaseOrdersResponse,
            syncSalesPlatformError: syncSalesPlatformError ?? self.syncSalesPlatformError,
            syncSalesRequest: syncSalesRequest ?? self.syncSalesRequest,
            syncSalesResponse: syncSalesResponse ?? self.syncSalesResponse,
            textToListingsRequest: textToListingsRequest ?? self.textToListingsRequest,
            textToListingsResponse: textToListingsResponse ?? self.textToListingsResponse,
            tiktokCreateListingRequest: tiktokCreateListingRequest ?? self.tiktokCreateListingRequest,
            tiktokCreateListingResponse: tiktokCreateListingResponse ?? self.tiktokCreateListingResponse,
            tiktokDeleteListingRequest: tiktokDeleteListingRequest ?? self.tiktokDeleteListingRequest,
            tiktokDeleteListingResponse: tiktokDeleteListingResponse ?? self.tiktokDeleteListingResponse,
            tiktokMarkShippedRequest: tiktokMarkShippedRequest ?? self.tiktokMarkShippedRequest,
            tiktokMarkShippedResponse: tiktokMarkShippedResponse ?? self.tiktokMarkShippedResponse,
            tiktokShippingProvidersRequest: tiktokShippingProvidersRequest ?? self.tiktokShippingProvidersRequest,
            tiktokShippingProvidersResponse: tiktokShippingProvidersResponse ?? self.tiktokShippingProvidersResponse,
            tiktokSuggestCategoryRequest: tiktokSuggestCategoryRequest ?? self.tiktokSuggestCategoryRequest,
            tiktokSuggestCategoryResponse: tiktokSuggestCategoryResponse ?? self.tiktokSuggestCategoryResponse,
            undoMercariAutoImportRequest: undoMercariAutoImportRequest ?? self.undoMercariAutoImportRequest,
            undoMercariAutoImportResponse: undoMercariAutoImportResponse ?? self.undoMercariAutoImportResponse,
            updateMercariListingStatusRequest: updateMercariListingStatusRequest ?? self.updateMercariListingStatusRequest,
            updateMercariListingStatusResponse: updateMercariListingStatusResponse ?? self.updateMercariListingStatusResponse,
            updateSaleStagesRequest: updateSaleStagesRequest ?? self.updateSaleStagesRequest,
            updateSaleStagesResponse: updateSaleStagesResponse ?? self.updateSaleStagesResponse,
            updateSaleStatusRequest: updateSaleStatusRequest ?? self.updateSaleStatusRequest,
            updateSaleStatusResponse: updateSaleStatusResponse ?? self.updateSaleStatusResponse,
            variant: variant ?? self.variant,
            weverseOrderTaskWithId: weverseOrderTaskWithId ?? self.weverseOrderTaskWithId
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - AdjustQuantityAndCascadeRequest
struct AdjustQuantityAndCascadeRequest: Codable, Equatable, Sendable {
    let amount: Int
    let mode: AdjustQuantityAndCascadeRequestMode
    let productId: String

    enum CodingKeys: String, CodingKey {
        case amount = "amount"
        case mode = "mode"
        case productId = "productId"
    }
}

// MARK: AdjustQuantityAndCascadeRequest convenience initializers and mutators

extension AdjustQuantityAndCascadeRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(AdjustQuantityAndCascadeRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        amount: Int? = nil,
        mode: AdjustQuantityAndCascadeRequestMode? = nil,
        productId: String? = nil
    ) -> AdjustQuantityAndCascadeRequest {
        return AdjustQuantityAndCascadeRequest(
            amount: amount ?? self.amount,
            mode: mode ?? self.mode,
            productId: productId ?? self.productId
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

enum AdjustQuantityAndCascadeRequestMode: String, Codable, Equatable, Sendable {
    case add = "add"
    case modeSet = "set"
    case remove = "remove"
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - AdjustQuantityAndCascadeResponse
struct AdjustQuantityAndCascadeResponse: Codable, Equatable, Sendable {
    let errors: [String: String]?
    let newQuantity: Int
    let outcome: AdjustQuantityAndCascadeResponseOutcome
    let platforms: [String: String]?
    let previousQuantity: Int
    let success: Bool

    enum CodingKeys: String, CodingKey {
        case errors = "errors"
        case newQuantity = "newQuantity"
        case outcome = "outcome"
        case platforms = "platforms"
        case previousQuantity = "previousQuantity"
        case success = "success"
    }
}

// MARK: AdjustQuantityAndCascadeResponse convenience initializers and mutators

extension AdjustQuantityAndCascadeResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(AdjustQuantityAndCascadeResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        errors: [String: String]?? = nil,
        newQuantity: Int? = nil,
        outcome: AdjustQuantityAndCascadeResponseOutcome? = nil,
        platforms: [String: String]?? = nil,
        previousQuantity: Int? = nil,
        success: Bool? = nil
    ) -> AdjustQuantityAndCascadeResponse {
        return AdjustQuantityAndCascadeResponse(
            errors: errors ?? self.errors,
            newQuantity: newQuantity ?? self.newQuantity,
            outcome: outcome ?? self.outcome,
            platforms: platforms ?? self.platforms,
            previousQuantity: previousQuantity ?? self.previousQuantity,
            success: success ?? self.success
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

enum AdjustQuantityAndCascadeResponseOutcome: String, Codable, Equatable, Sendable {
    case restocked = "restocked"
    case soldOut = "sold-out"
    case unchanged = "unchanged"
    case updated = "updated"
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - AliexpressCreateRestockOrderRequest
struct AliexpressCreateRestockOrderRequest: Codable, Equatable, Sendable {
    let address: Address
    let productId: String
    let quantity: Int
    let variantSku: String?

    enum CodingKeys: String, CodingKey {
        case address = "address"
        case productId = "productId"
        case quantity = "quantity"
        case variantSku = "variantSku"
    }
}

// MARK: AliexpressCreateRestockOrderRequest convenience initializers and mutators

extension AliexpressCreateRestockOrderRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(AliexpressCreateRestockOrderRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        address: Address? = nil,
        productId: String? = nil,
        quantity: Int? = nil,
        variantSku: String?? = nil
    ) -> AliexpressCreateRestockOrderRequest {
        return AliexpressCreateRestockOrderRequest(
            address: address ?? self.address,
            productId: productId ?? self.productId,
            quantity: quantity ?? self.quantity,
            variantSku: variantSku ?? self.variantSku
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - Address
struct Address: Codable, Equatable, Sendable {
    let city: String
    let country: String?
    let fullName: String
    let line1: String
    let line2: String?
    let phone: String
    let state: String
    let zip: String

    enum CodingKeys: String, CodingKey {
        case city = "city"
        case country = "country"
        case fullName = "fullName"
        case line1 = "line1"
        case line2 = "line2"
        case phone = "phone"
        case state = "state"
        case zip = "zip"
    }
}

// MARK: Address convenience initializers and mutators

extension Address {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(Address.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        city: String? = nil,
        country: String?? = nil,
        fullName: String? = nil,
        line1: String? = nil,
        line2: String?? = nil,
        phone: String? = nil,
        state: String? = nil,
        zip: String? = nil
    ) -> Address {
        return Address(
            city: city ?? self.city,
            country: country ?? self.country,
            fullName: fullName ?? self.fullName,
            line1: line1 ?? self.line1,
            line2: line2 ?? self.line2,
            phone: phone ?? self.phone,
            state: state ?? self.state,
            zip: zip ?? self.zip
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - AliexpressCreateRestockOrderResponse
struct AliexpressCreateRestockOrderResponse: Codable, Equatable, Sendable {
    let aeOrderIds: [String]
    let purchaseOrderId: String
    let status: AliexpressCreateRestockOrderResponseStatus

    enum CodingKeys: String, CodingKey {
        case aeOrderIds = "aeOrderIds"
        case purchaseOrderId = "purchaseOrderId"
        case status = "status"
    }
}

// MARK: AliexpressCreateRestockOrderResponse convenience initializers and mutators

extension AliexpressCreateRestockOrderResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(AliexpressCreateRestockOrderResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        aeOrderIds: [String]? = nil,
        purchaseOrderId: String? = nil,
        status: AliexpressCreateRestockOrderResponseStatus? = nil
    ) -> AliexpressCreateRestockOrderResponse {
        return AliexpressCreateRestockOrderResponse(
            aeOrderIds: aeOrderIds ?? self.aeOrderIds,
            purchaseOrderId: purchaseOrderId ?? self.purchaseOrderId,
            status: status ?? self.status
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

enum AliexpressCreateRestockOrderResponseStatus: String, Codable, Equatable, Sendable {
    case cancelled = "cancelled"
    case delivered = "delivered"
    case paid = "paid"
    case placed = "placed"
    case received = "received"
    case shipped = "shipped"
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - ApplyCrossPostRulesRequest
struct ApplyCrossPostRulesRequest: Codable, Equatable, Sendable {
    let productId: String

    enum CodingKeys: String, CodingKey {
        case productId = "productId"
    }
}

// MARK: ApplyCrossPostRulesRequest convenience initializers and mutators

extension ApplyCrossPostRulesRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(ApplyCrossPostRulesRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        productId: String? = nil
    ) -> ApplyCrossPostRulesRequest {
        return ApplyCrossPostRulesRequest(
            productId: productId ?? self.productId
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - ApplyCrossPostRulesResponse
struct ApplyCrossPostRulesResponse: Codable, Equatable, Sendable {
    let listingPrice: Double?
    let matched: Bool
    let platforms: [String: String]?
    let ruleId: String?

    enum CodingKeys: String, CodingKey {
        case listingPrice = "listingPrice"
        case matched = "matched"
        case platforms = "platforms"
        case ruleId = "ruleId"
    }
}

// MARK: ApplyCrossPostRulesResponse convenience initializers and mutators

extension ApplyCrossPostRulesResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(ApplyCrossPostRulesResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        listingPrice: Double?? = nil,
        matched: Bool? = nil,
        platforms: [String: String]?? = nil,
        ruleId: String?? = nil
    ) -> ApplyCrossPostRulesResponse {
        return ApplyCrossPostRulesResponse(
            listingPrice: listingPrice ?? self.listingPrice,
            matched: matched ?? self.matched,
            platforms: platforms ?? self.platforms,
            ruleId: ruleId ?? self.ruleId
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

enum BackgroundScope: String, Codable, Equatable, Sendable {
    case all = "all"
    case cover = "cover"
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - BulkDraftsFromTextRequest
struct BulkDraftsFromTextRequest: Codable, Equatable, Sendable {
    let context: String?
    let maxItems: Int?
    let pendingItems: [PendingItem]?
    let text: String?

    enum CodingKeys: String, CodingKey {
        case context = "context"
        case maxItems = "maxItems"
        case pendingItems = "pendingItems"
        case text = "text"
    }
}

// MARK: BulkDraftsFromTextRequest convenience initializers and mutators

extension BulkDraftsFromTextRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(BulkDraftsFromTextRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        context: String?? = nil,
        maxItems: Int?? = nil,
        pendingItems: [PendingItem]?? = nil,
        text: String?? = nil
    ) -> BulkDraftsFromTextRequest {
        return BulkDraftsFromTextRequest(
            context: context ?? self.context,
            maxItems: maxItems ?? self.maxItems,
            pendingItems: pendingItems ?? self.pendingItems,
            text: text ?? self.text
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - PendingItem
struct PendingItem: Codable, Equatable, Sendable {
    let brand: String?
    let bundleItems: [String]
    let category: String?
    let componentQueries: [String]
    let condition: Condition
    let description: String
    let heightIn: Double?
    let included: Included?
    let isBundle: Bool
    let lengthIn: Double?
    let links: [Int]?
    let media: Media?
    let members: [Member]?
    let quantity: Int
    let searchQuery: String
    let shortTitle: String
    let source: SourceProduct?
    let sourceText: String
    let suggestedPrice: Double?
    let tags: [String]
    let title: String
    let userPrice: Double?
    let weightOz: Double?
    let widthIn: Double?

    enum CodingKeys: String, CodingKey {
        case brand = "brand"
        case bundleItems = "bundleItems"
        case category = "category"
        case componentQueries = "componentQueries"
        case condition = "condition"
        case description = "description"
        case heightIn = "heightIn"
        case included = "included"
        case isBundle = "isBundle"
        case lengthIn = "lengthIn"
        case links = "links"
        case media = "media"
        case members = "members"
        case quantity = "quantity"
        case searchQuery = "searchQuery"
        case shortTitle = "shortTitle"
        case source = "source"
        case sourceText = "sourceText"
        case suggestedPrice = "suggestedPrice"
        case tags = "tags"
        case title = "title"
        case userPrice = "userPrice"
        case weightOz = "weightOz"
        case widthIn = "widthIn"
    }
}

// MARK: PendingItem convenience initializers and mutators

extension PendingItem {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(PendingItem.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        brand: String?? = nil,
        bundleItems: [String]? = nil,
        category: String?? = nil,
        componentQueries: [String]? = nil,
        condition: Condition? = nil,
        description: String? = nil,
        heightIn: Double?? = nil,
        included: Included?? = nil,
        isBundle: Bool? = nil,
        lengthIn: Double?? = nil,
        links: [Int]?? = nil,
        media: Media?? = nil,
        members: [Member]?? = nil,
        quantity: Int? = nil,
        searchQuery: String? = nil,
        shortTitle: String? = nil,
        source: SourceProduct?? = nil,
        sourceText: String? = nil,
        suggestedPrice: Double?? = nil,
        tags: [String]? = nil,
        title: String? = nil,
        userPrice: Double?? = nil,
        weightOz: Double?? = nil,
        widthIn: Double?? = nil
    ) -> PendingItem {
        return PendingItem(
            brand: brand ?? self.brand,
            bundleItems: bundleItems ?? self.bundleItems,
            category: category ?? self.category,
            componentQueries: componentQueries ?? self.componentQueries,
            condition: condition ?? self.condition,
            description: description ?? self.description,
            heightIn: heightIn ?? self.heightIn,
            included: included ?? self.included,
            isBundle: isBundle ?? self.isBundle,
            lengthIn: lengthIn ?? self.lengthIn,
            links: links ?? self.links,
            media: media ?? self.media,
            members: members ?? self.members,
            quantity: quantity ?? self.quantity,
            searchQuery: searchQuery ?? self.searchQuery,
            shortTitle: shortTitle ?? self.shortTitle,
            source: source ?? self.source,
            sourceText: sourceText ?? self.sourceText,
            suggestedPrice: suggestedPrice ?? self.suggestedPrice,
            tags: tags ?? self.tags,
            title: title ?? self.title,
            userPrice: userPrice ?? self.userPrice,
            weightOz: weightOz ?? self.weightOz,
            widthIn: widthIn ?? self.widthIn
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

enum Condition: String, Codable, Equatable, Sendable {
    case fair = "fair"
    case forparts = "forparts"
    case good = "good"
    case likenew = "likenew"
    case new = "new"
    case poor = "poor"
}

enum Included: String, Codable, Equatable, Sendable {
    case complete = "complete"
    case loose = "loose"
    case packaging = "packaging"
    case partial = "partial"
    case sealed = "sealed"
    case unknown = "unknown"
}

enum Media: String, Codable, Equatable, Sendable {
    case cartridge = "cartridge"
    case disc = "disc"
    case other = "other"
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - Member
struct Member: Codable, Equatable, Sendable {
    let searchQuery: String
    let title: String

    enum CodingKeys: String, CodingKey {
        case searchQuery = "searchQuery"
        case title = "title"
    }
}

// MARK: Member convenience initializers and mutators

extension Member {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(Member.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        searchQuery: String? = nil,
        title: String? = nil
    ) -> Member {
        return Member(
            searchQuery: searchQuery ?? self.searchQuery,
            title: title ?? self.title
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - SourceProduct
struct SourceProduct: Codable, Equatable, Sendable {
    let aspects: [String: String]?
    let description: String?
    let ebayCategoryId: String?
    let ebayConditionId: String?
    let epid: String?
    let imageUrls: [String]
    let price: Double?
    let source: SourceProductSource
    let sourceId: String?
    let status: SourceProductStatus
    let title: String?
    let url: String

    enum CodingKeys: String, CodingKey {
        case aspects = "aspects"
        case description = "description"
        case ebayCategoryId = "ebayCategoryId"
        case ebayConditionId = "ebayConditionId"
        case epid = "epid"
        case imageUrls = "imageUrls"
        case price = "price"
        case source = "source"
        case sourceId = "sourceId"
        case status = "status"
        case title = "title"
        case url = "url"
    }
}

// MARK: SourceProduct convenience initializers and mutators

extension SourceProduct {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(SourceProduct.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        aspects: [String: String]?? = nil,
        description: String?? = nil,
        ebayCategoryId: String?? = nil,
        ebayConditionId: String?? = nil,
        epid: String?? = nil,
        imageUrls: [String]? = nil,
        price: Double?? = nil,
        source: SourceProductSource? = nil,
        sourceId: String?? = nil,
        status: SourceProductStatus? = nil,
        title: String?? = nil,
        url: String? = nil
    ) -> SourceProduct {
        return SourceProduct(
            aspects: aspects ?? self.aspects,
            description: description ?? self.description,
            ebayCategoryId: ebayCategoryId ?? self.ebayCategoryId,
            ebayConditionId: ebayConditionId ?? self.ebayConditionId,
            epid: epid ?? self.epid,
            imageUrls: imageUrls ?? self.imageUrls,
            price: price ?? self.price,
            source: source ?? self.source,
            sourceId: sourceId ?? self.sourceId,
            status: status ?? self.status,
            title: title ?? self.title,
            url: url ?? self.url
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

enum SourceProductSource: String, Codable, Equatable, Sendable {
    case aliexpress = "aliexpress"
    case amazon = "amazon"
    case ebay = "ebay"
    case web = "web"
    case weverse = "weverse"
}

enum SourceProductStatus: String, Codable, Equatable, Sendable {
    case failed = "failed"
    case ok = "ok"
    case partial = "partial"
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - BulkDraftsFromTextResponse
struct BulkDraftsFromTextResponse: Codable, Equatable, Sendable {
    let aiModel: String
    let aiPromptVersion: String
    let context: String
    let drafts: [DraftProposal]
    let links: [BulkDraftsFromTextResponseLink]?
    let needsDecision: [BulkDraftsFromTextResponseNeedsDecision]?
    let remaining: [PendingItem]
    let unparsedText: String

    enum CodingKeys: String, CodingKey {
        case aiModel = "aiModel"
        case aiPromptVersion = "aiPromptVersion"
        case context = "context"
        case drafts = "drafts"
        case links = "links"
        case needsDecision = "needsDecision"
        case remaining = "remaining"
        case unparsedText = "unparsedText"
    }
}

// MARK: BulkDraftsFromTextResponse convenience initializers and mutators

extension BulkDraftsFromTextResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(BulkDraftsFromTextResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        aiModel: String? = nil,
        aiPromptVersion: String? = nil,
        context: String? = nil,
        drafts: [DraftProposal]? = nil,
        links: [BulkDraftsFromTextResponseLink]?? = nil,
        needsDecision: [BulkDraftsFromTextResponseNeedsDecision]?? = nil,
        remaining: [PendingItem]? = nil,
        unparsedText: String? = nil
    ) -> BulkDraftsFromTextResponse {
        return BulkDraftsFromTextResponse(
            aiModel: aiModel ?? self.aiModel,
            aiPromptVersion: aiPromptVersion ?? self.aiPromptVersion,
            context: context ?? self.context,
            drafts: drafts ?? self.drafts,
            links: links ?? self.links,
            needsDecision: needsDecision ?? self.needsDecision,
            remaining: remaining ?? self.remaining,
            unparsedText: unparsedText ?? self.unparsedText
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - DraftProposal
struct DraftProposal: Codable, Equatable, Sendable {
    let brand: String?
    let bundleItems: [String]
    let category: String?
    let comps: [Comp]
    let condition: Condition
    let description: String
    let ebayCategoryId: String?
    let ebayConditionId: String?
    let epid: String?
    let heightIn: Double?
    let imageSource: ImageSource
    let imageUrls: [String]
    let included: Included?
    let isBundle: Bool
    let itemSpecifics: [String: String]?
    let lengthIn: Double?
    let marketPrice: Double?
    let marketPriceSource: MarketPriceSource?
    let media: Media?
    let photoCandidates: [PhotoCandidate]?
    let photoMatch: PhotoMatch?
    let priceSource: PriceSource
    let quantity: Int
    let searchQuery: String?
    let shortTitle: String
    let similarItemId: String?
    let source: SourceProductSource?
    let sourceId: String?
    let sourcePrice: Double?
    let sourceText: String
    let sourceUrl: String?
    let suggestedPrice: Double?
    let tags: [String]
    let title: String
    let weightOz: Double?
    let widthIn: Double?

    enum CodingKeys: String, CodingKey {
        case brand = "brand"
        case bundleItems = "bundleItems"
        case category = "category"
        case comps = "comps"
        case condition = "condition"
        case description = "description"
        case ebayCategoryId = "ebayCategoryId"
        case ebayConditionId = "ebayConditionId"
        case epid = "epid"
        case heightIn = "heightIn"
        case imageSource = "imageSource"
        case imageUrls = "imageUrls"
        case included = "included"
        case isBundle = "isBundle"
        case itemSpecifics = "itemSpecifics"
        case lengthIn = "lengthIn"
        case marketPrice = "marketPrice"
        case marketPriceSource = "marketPriceSource"
        case media = "media"
        case photoCandidates = "photoCandidates"
        case photoMatch = "photoMatch"
        case priceSource = "priceSource"
        case quantity = "quantity"
        case searchQuery = "searchQuery"
        case shortTitle = "shortTitle"
        case similarItemId = "similarItemId"
        case source = "source"
        case sourceId = "sourceId"
        case sourcePrice = "sourcePrice"
        case sourceText = "sourceText"
        case sourceUrl = "sourceUrl"
        case suggestedPrice = "suggestedPrice"
        case tags = "tags"
        case title = "title"
        case weightOz = "weightOz"
        case widthIn = "widthIn"
    }
}

// MARK: DraftProposal convenience initializers and mutators

extension DraftProposal {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(DraftProposal.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        brand: String?? = nil,
        bundleItems: [String]? = nil,
        category: String?? = nil,
        comps: [Comp]? = nil,
        condition: Condition? = nil,
        description: String? = nil,
        ebayCategoryId: String?? = nil,
        ebayConditionId: String?? = nil,
        epid: String?? = nil,
        heightIn: Double?? = nil,
        imageSource: ImageSource? = nil,
        imageUrls: [String]? = nil,
        included: Included?? = nil,
        isBundle: Bool? = nil,
        itemSpecifics: [String: String]?? = nil,
        lengthIn: Double?? = nil,
        marketPrice: Double?? = nil,
        marketPriceSource: MarketPriceSource?? = nil,
        media: Media?? = nil,
        photoCandidates: [PhotoCandidate]?? = nil,
        photoMatch: PhotoMatch?? = nil,
        priceSource: PriceSource? = nil,
        quantity: Int? = nil,
        searchQuery: String?? = nil,
        shortTitle: String? = nil,
        similarItemId: String?? = nil,
        source: SourceProductSource?? = nil,
        sourceId: String?? = nil,
        sourcePrice: Double?? = nil,
        sourceText: String? = nil,
        sourceUrl: String?? = nil,
        suggestedPrice: Double?? = nil,
        tags: [String]? = nil,
        title: String? = nil,
        weightOz: Double?? = nil,
        widthIn: Double?? = nil
    ) -> DraftProposal {
        return DraftProposal(
            brand: brand ?? self.brand,
            bundleItems: bundleItems ?? self.bundleItems,
            category: category ?? self.category,
            comps: comps ?? self.comps,
            condition: condition ?? self.condition,
            description: description ?? self.description,
            ebayCategoryId: ebayCategoryId ?? self.ebayCategoryId,
            ebayConditionId: ebayConditionId ?? self.ebayConditionId,
            epid: epid ?? self.epid,
            heightIn: heightIn ?? self.heightIn,
            imageSource: imageSource ?? self.imageSource,
            imageUrls: imageUrls ?? self.imageUrls,
            included: included ?? self.included,
            isBundle: isBundle ?? self.isBundle,
            itemSpecifics: itemSpecifics ?? self.itemSpecifics,
            lengthIn: lengthIn ?? self.lengthIn,
            marketPrice: marketPrice ?? self.marketPrice,
            marketPriceSource: marketPriceSource ?? self.marketPriceSource,
            media: media ?? self.media,
            photoCandidates: photoCandidates ?? self.photoCandidates,
            photoMatch: photoMatch ?? self.photoMatch,
            priceSource: priceSource ?? self.priceSource,
            quantity: quantity ?? self.quantity,
            searchQuery: searchQuery ?? self.searchQuery,
            shortTitle: shortTitle ?? self.shortTitle,
            similarItemId: similarItemId ?? self.similarItemId,
            source: source ?? self.source,
            sourceId: sourceId ?? self.sourceId,
            sourcePrice: sourcePrice ?? self.sourcePrice,
            sourceText: sourceText ?? self.sourceText,
            sourceUrl: sourceUrl ?? self.sourceUrl,
            suggestedPrice: suggestedPrice ?? self.suggestedPrice,
            tags: tags ?? self.tags,
            title: title ?? self.title,
            weightOz: weightOz ?? self.weightOz,
            widthIn: widthIn ?? self.widthIn
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - Comp
struct Comp: Codable, Equatable, Sendable {
    let itemWebUrl: String?
    let price: Double?
    let title: String

    enum CodingKeys: String, CodingKey {
        case itemWebUrl = "itemWebUrl"
        case price = "price"
        case title = "title"
    }
}

// MARK: Comp convenience initializers and mutators

extension Comp {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(Comp.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        itemWebUrl: String?? = nil,
        price: Double?? = nil,
        title: String? = nil
    ) -> Comp {
        return Comp(
            itemWebUrl: itemWebUrl ?? self.itemWebUrl,
            price: price ?? self.price,
            title: title ?? self.title
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

enum ImageSource: String, Codable, Equatable, Sendable {
    case ebay = "ebay"
    case generated = "generated"
    case google = "google"
    case none = "none"
    case source = "source"
}

enum MarketPriceSource: String, Codable, Equatable, Sendable {
    case ai = "ai"
    case comps = "comps"
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - PhotoCandidate
struct PhotoCandidate: Codable, Equatable, Sendable {
    let imageUrl: String
    let included: Included
    let itemId: String
    let itemWebUrl: String?
    let markers: [String]
    let price: Double?
    let strong: Bool
    let title: String

    enum CodingKeys: String, CodingKey {
        case imageUrl = "imageUrl"
        case included = "included"
        case itemId = "itemId"
        case itemWebUrl = "itemWebUrl"
        case markers = "markers"
        case price = "price"
        case strong = "strong"
        case title = "title"
    }
}

// MARK: PhotoCandidate convenience initializers and mutators

extension PhotoCandidate {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(PhotoCandidate.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        imageUrl: String? = nil,
        included: Included? = nil,
        itemId: String? = nil,
        itemWebUrl: String?? = nil,
        markers: [String]? = nil,
        price: Double?? = nil,
        strong: Bool? = nil,
        title: String? = nil
    ) -> PhotoCandidate {
        return PhotoCandidate(
            imageUrl: imageUrl ?? self.imageUrl,
            included: included ?? self.included,
            itemId: itemId ?? self.itemId,
            itemWebUrl: itemWebUrl ?? self.itemWebUrl,
            markers: markers ?? self.markers,
            price: price ?? self.price,
            strong: strong ?? self.strong,
            title: title ?? self.title
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

enum PhotoMatch: String, Codable, Equatable, Sendable {
    case none = "none"
    case photoMatchWeak = "weak"
    case strong = "strong"
}

enum PriceSource: String, Codable, Equatable, Sendable {
    case ai = "ai"
    case comps = "comps"
    case none = "none"
    case user = "user"
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - BulkDraftsFromTextResponseLink
struct BulkDraftsFromTextResponseLink: Codable, Equatable, Sendable {
    let error: String?
    let source: SourceProductSource
    let status: SourceProductStatus
    let title: String?
    let url: String

    enum CodingKeys: String, CodingKey {
        case error = "error"
        case source = "source"
        case status = "status"
        case title = "title"
        case url = "url"
    }
}

// MARK: BulkDraftsFromTextResponseLink convenience initializers and mutators

extension BulkDraftsFromTextResponseLink {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(BulkDraftsFromTextResponseLink.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        error: String?? = nil,
        source: SourceProductSource? = nil,
        status: SourceProductStatus? = nil,
        title: String?? = nil,
        url: String? = nil
    ) -> BulkDraftsFromTextResponseLink {
        return BulkDraftsFromTextResponseLink(
            error: error ?? self.error,
            source: source ?? self.source,
            status: status ?? self.status,
            title: title ?? self.title,
            url: url ?? self.url
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - BulkDraftsFromTextResponseNeedsDecision
struct BulkDraftsFromTextResponseNeedsDecision: Codable, Equatable, Sendable {
    let asBundle: PendingItem
    let asIndividual: [PendingItem]
    let memberTitles: [String]
    let sourceText: String
    let title: String

    enum CodingKeys: String, CodingKey {
        case asBundle = "asBundle"
        case asIndividual = "asIndividual"
        case memberTitles = "memberTitles"
        case sourceText = "sourceText"
        case title = "title"
    }
}

// MARK: BulkDraftsFromTextResponseNeedsDecision convenience initializers and mutators

extension BulkDraftsFromTextResponseNeedsDecision {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(BulkDraftsFromTextResponseNeedsDecision.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        asBundle: PendingItem? = nil,
        asIndividual: [PendingItem]? = nil,
        memberTitles: [String]? = nil,
        sourceText: String? = nil,
        title: String? = nil
    ) -> BulkDraftsFromTextResponseNeedsDecision {
        return BulkDraftsFromTextResponseNeedsDecision(
            asBundle: asBundle ?? self.asBundle,
            asIndividual: asIndividual ?? self.asIndividual,
            memberTitles: memberTitles ?? self.memberTitles,
            sourceText: sourceText ?? self.sourceText,
            title: title ?? self.title
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - CommitError
struct CommitError: Codable, Equatable, Sendable {
    let error: String
    let title: String

    enum CodingKeys: String, CodingKey {
        case error = "error"
        case title = "title"
    }
}

// MARK: CommitError convenience initializers and mutators

extension CommitError {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(CommitError.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        error: String? = nil,
        title: String? = nil
    ) -> CommitError {
        return CommitError(
            error: error ?? self.error,
            title: title ?? self.title
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - CommitListingProposalsRequest
struct CommitListingProposalsRequest: Codable, Equatable, Sendable {
    let proposals: [DraftProposal]

    enum CodingKeys: String, CodingKey {
        case proposals = "proposals"
    }
}

// MARK: CommitListingProposalsRequest convenience initializers and mutators

extension CommitListingProposalsRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(CommitListingProposalsRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        proposals: [DraftProposal]? = nil
    ) -> CommitListingProposalsRequest {
        return CommitListingProposalsRequest(
            proposals: proposals ?? self.proposals
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - CommitListingProposalsResponse
struct CommitListingProposalsResponse: Codable, Equatable, Sendable {
    let errors: [CommitError]
    let productIds: [String]

    enum CodingKeys: String, CodingKey {
        case errors = "errors"
        case productIds = "productIds"
    }
}

// MARK: CommitListingProposalsResponse convenience initializers and mutators

extension CommitListingProposalsResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(CommitListingProposalsResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        errors: [CommitError]? = nil,
        productIds: [String]? = nil
    ) -> CommitListingProposalsResponse {
        return CommitListingProposalsResponse(
            errors: errors ?? self.errors,
            productIds: productIds ?? self.productIds
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - DecrementAndCascadeRequest
struct DecrementAndCascadeRequest: Codable, Equatable, Sendable {
    let platform: DecrementAndCascadeRequestPlatform
    let productId: String
    let variantSku: String?

    enum CodingKeys: String, CodingKey {
        case platform = "platform"
        case productId = "productId"
        case variantSku = "variantSku"
    }
}

// MARK: DecrementAndCascadeRequest convenience initializers and mutators

extension DecrementAndCascadeRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(DecrementAndCascadeRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        platform: DecrementAndCascadeRequestPlatform? = nil,
        productId: String? = nil,
        variantSku: String?? = nil
    ) -> DecrementAndCascadeRequest {
        return DecrementAndCascadeRequest(
            platform: platform ?? self.platform,
            productId: productId ?? self.productId,
            variantSku: variantSku ?? self.variantSku
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

enum DecrementAndCascadeRequestPlatform: String, Codable, Equatable, Sendable {
    case ebay = "ebay"
    case etsy = "etsy"
    case manual = "manual"
    case mercari = "mercari"
    case tiktok = "tiktok"
    case wonni = "wonni"
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - DecrementAndCascadeResponse
struct DecrementAndCascadeResponse: Codable, Equatable, Sendable {
    let cascade: DecrementAndCascadeResponseCascade
    let success: Bool

    enum CodingKeys: String, CodingKey {
        case cascade = "cascade"
        case success = "success"
    }
}

// MARK: DecrementAndCascadeResponse convenience initializers and mutators

extension DecrementAndCascadeResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(DecrementAndCascadeResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        cascade: DecrementAndCascadeResponseCascade? = nil,
        success: Bool? = nil
    ) -> DecrementAndCascadeResponse {
        return DecrementAndCascadeResponse(
            cascade: cascade ?? self.cascade,
            success: success ?? self.success
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - DecrementAndCascadeResponseCascade
struct DecrementAndCascadeResponseCascade: Codable, Equatable, Sendable {
    let newQuantity: Int?
    let platforms: [String: PlatformValue]
    let previousQuantity: Int?
    let productId: String?
    let soldOut: Bool

    enum CodingKeys: String, CodingKey {
        case newQuantity = "newQuantity"
        case platforms = "platforms"
        case previousQuantity = "previousQuantity"
        case productId = "productId"
        case soldOut = "soldOut"
    }
}

// MARK: DecrementAndCascadeResponseCascade convenience initializers and mutators

extension DecrementAndCascadeResponseCascade {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(DecrementAndCascadeResponseCascade.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        newQuantity: Int?? = nil,
        platforms: [String: PlatformValue]? = nil,
        previousQuantity: Int?? = nil,
        productId: String?? = nil,
        soldOut: Bool? = nil
    ) -> DecrementAndCascadeResponseCascade {
        return DecrementAndCascadeResponseCascade(
            newQuantity: newQuantity ?? self.newQuantity,
            platforms: platforms ?? self.platforms,
            previousQuantity: previousQuantity ?? self.previousQuantity,
            productId: productId ?? self.productId,
            soldOut: soldOut ?? self.soldOut
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

enum PlatformValue: String, Codable, Equatable, Sendable {
    case failed = "failed"
    case pendingManual = "pending-manual"
    case skipped = "skipped"
    case updated = "updated"
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - DeleteProductEverywhereRequest
struct DeleteProductEverywhereRequest: Codable, Equatable, Sendable {
    let productId: String

    enum CodingKeys: String, CodingKey {
        case productId = "productId"
    }
}

// MARK: DeleteProductEverywhereRequest convenience initializers and mutators

extension DeleteProductEverywhereRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(DeleteProductEverywhereRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        productId: String? = nil
    ) -> DeleteProductEverywhereRequest {
        return DeleteProductEverywhereRequest(
            productId: productId ?? self.productId
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - DeleteProductEverywhereResponse
struct DeleteProductEverywhereResponse: Codable, Equatable, Sendable {
    let deleted: Bool
    let failed: [DeleteProductEverywhereResponseFailed]
    let manualRemoval: [String]
    let removedFrom: [String]

    enum CodingKeys: String, CodingKey {
        case deleted = "deleted"
        case failed = "failed"
        case manualRemoval = "manualRemoval"
        case removedFrom = "removedFrom"
    }
}

// MARK: DeleteProductEverywhereResponse convenience initializers and mutators

extension DeleteProductEverywhereResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(DeleteProductEverywhereResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        deleted: Bool? = nil,
        failed: [DeleteProductEverywhereResponseFailed]? = nil,
        manualRemoval: [String]? = nil,
        removedFrom: [String]? = nil
    ) -> DeleteProductEverywhereResponse {
        return DeleteProductEverywhereResponse(
            deleted: deleted ?? self.deleted,
            failed: failed ?? self.failed,
            manualRemoval: manualRemoval ?? self.manualRemoval,
            removedFrom: removedFrom ?? self.removedFrom
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - DeleteProductEverywhereResponseFailed
struct DeleteProductEverywhereResponseFailed: Codable, Equatable, Sendable {
    let error: String
    let platform: String

    enum CodingKeys: String, CodingKey {
        case error = "error"
        case platform = "platform"
    }
}

// MARK: DeleteProductEverywhereResponseFailed convenience initializers and mutators

extension DeleteProductEverywhereResponseFailed {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(DeleteProductEverywhereResponseFailed.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        error: String? = nil,
        platform: String? = nil
    ) -> DeleteProductEverywhereResponseFailed {
        return DeleteProductEverywhereResponseFailed(
            error: error ?? self.error,
            platform: platform ?? self.platform
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - DetectMercariPullSyncDiffRequest
struct DetectMercariPullSyncDiffRequest: Codable, Equatable, Sendable {
    let productId: String
    let scraped: DetectMercariPullSyncDiffRequestScraped

    enum CodingKeys: String, CodingKey {
        case productId = "productId"
        case scraped = "scraped"
    }
}

// MARK: DetectMercariPullSyncDiffRequest convenience initializers and mutators

extension DetectMercariPullSyncDiffRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(DetectMercariPullSyncDiffRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        productId: String? = nil,
        scraped: DetectMercariPullSyncDiffRequestScraped? = nil
    ) -> DetectMercariPullSyncDiffRequest {
        return DetectMercariPullSyncDiffRequest(
            productId: productId ?? self.productId,
            scraped: scraped ?? self.scraped
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - DetectMercariPullSyncDiffRequestScraped
struct DetectMercariPullSyncDiffRequestScraped: Codable, Equatable, Sendable {
    let description: String?
    let photoUrls: [String]?
    let price: Double?
    let status: String?
    let title: String?

    enum CodingKeys: String, CodingKey {
        case description = "description"
        case photoUrls = "photoUrls"
        case price = "price"
        case status = "status"
        case title = "title"
    }
}

// MARK: DetectMercariPullSyncDiffRequestScraped convenience initializers and mutators

extension DetectMercariPullSyncDiffRequestScraped {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(DetectMercariPullSyncDiffRequestScraped.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        description: String?? = nil,
        photoUrls: [String]?? = nil,
        price: Double?? = nil,
        status: String?? = nil,
        title: String?? = nil
    ) -> DetectMercariPullSyncDiffRequestScraped {
        return DetectMercariPullSyncDiffRequestScraped(
            description: description ?? self.description,
            photoUrls: photoUrls ?? self.photoUrls,
            price: price ?? self.price,
            status: status ?? self.status,
            title: title ?? self.title
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - DetectMercariPullSyncDiffResponse
struct DetectMercariPullSyncDiffResponse: Codable, Sendable {
    let diffs: [DetectMercariPullSyncDiffResponseDiff]
    let inSync: Bool
    let productId: String

    enum CodingKeys: String, CodingKey {
        case diffs = "diffs"
        case inSync = "inSync"
        case productId = "productId"
    }
}

// MARK: DetectMercariPullSyncDiffResponse convenience initializers and mutators

extension DetectMercariPullSyncDiffResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(DetectMercariPullSyncDiffResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        diffs: [DetectMercariPullSyncDiffResponseDiff]? = nil,
        inSync: Bool? = nil,
        productId: String? = nil
    ) -> DetectMercariPullSyncDiffResponse {
        return DetectMercariPullSyncDiffResponse(
            diffs: diffs ?? self.diffs,
            inSync: inSync ?? self.inSync,
            productId: productId ?? self.productId
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - DetectMercariPullSyncDiffResponseDiff
struct DetectMercariPullSyncDiffResponseDiff: Codable, Sendable {
    let field: Field
    let mercariValue: JSONAny
    let productValue: JSONAny

    enum CodingKeys: String, CodingKey {
        case field = "field"
        case mercariValue = "mercariValue"
        case productValue = "productValue"
    }
}

// MARK: DetectMercariPullSyncDiffResponseDiff convenience initializers and mutators

extension DetectMercariPullSyncDiffResponseDiff {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(DetectMercariPullSyncDiffResponseDiff.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        field: Field? = nil,
        mercariValue: JSONAny? = nil,
        productValue: JSONAny? = nil
    ) -> DetectMercariPullSyncDiffResponseDiff {
        return DetectMercariPullSyncDiffResponseDiff(
            field: field ?? self.field,
            mercariValue: mercariValue ?? self.mercariValue,
            productValue: productValue ?? self.productValue
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

enum Field: String, Codable, Equatable, Sendable {
    case description = "description"
    case photos = "photos"
    case price = "price"
    case status = "status"
    case title = "title"
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - DraftPhotoCandidateDetailRequest
struct DraftPhotoCandidateDetailRequest: Codable, Equatable, Sendable {
    let isBundle: Bool?
    let itemId: String

    enum CodingKeys: String, CodingKey {
        case isBundle = "isBundle"
        case itemId = "itemId"
    }
}

// MARK: DraftPhotoCandidateDetailRequest convenience initializers and mutators

extension DraftPhotoCandidateDetailRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(DraftPhotoCandidateDetailRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        isBundle: Bool?? = nil,
        itemId: String? = nil
    ) -> DraftPhotoCandidateDetailRequest {
        return DraftPhotoCandidateDetailRequest(
            isBundle: isBundle ?? self.isBundle,
            itemId: itemId ?? self.itemId
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - DraftPhotoCandidateDetailResponse
struct DraftPhotoCandidateDetailResponse: Codable, Equatable, Sendable {
    let ebayCategoryId: String?
    let ebayConditionId: String?
    let epid: String?
    let imageUrls: [String]
    let itemSpecifics: [String: String]?
    let title: String

    enum CodingKeys: String, CodingKey {
        case ebayCategoryId = "ebayCategoryId"
        case ebayConditionId = "ebayConditionId"
        case epid = "epid"
        case imageUrls = "imageUrls"
        case itemSpecifics = "itemSpecifics"
        case title = "title"
    }
}

// MARK: DraftPhotoCandidateDetailResponse convenience initializers and mutators

extension DraftPhotoCandidateDetailResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(DraftPhotoCandidateDetailResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        ebayCategoryId: String?? = nil,
        ebayConditionId: String?? = nil,
        epid: String?? = nil,
        imageUrls: [String]? = nil,
        itemSpecifics: [String: String]?? = nil,
        title: String? = nil
    ) -> DraftPhotoCandidateDetailResponse {
        return DraftPhotoCandidateDetailResponse(
            ebayCategoryId: ebayCategoryId ?? self.ebayCategoryId,
            ebayConditionId: ebayConditionId ?? self.ebayConditionId,
            epid: epid ?? self.epid,
            imageUrls: imageUrls ?? self.imageUrls,
            itemSpecifics: itemSpecifics ?? self.itemSpecifics,
            title: title ?? self.title
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - DraftPhotoCandidatesRequest
struct DraftPhotoCandidatesRequest: Codable, Equatable, Sendable {
    let included: Included?
    let query: String

    enum CodingKeys: String, CodingKey {
        case included = "included"
        case query = "query"
    }
}

// MARK: DraftPhotoCandidatesRequest convenience initializers and mutators

extension DraftPhotoCandidatesRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(DraftPhotoCandidatesRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        included: Included?? = nil,
        query: String? = nil
    ) -> DraftPhotoCandidatesRequest {
        return DraftPhotoCandidatesRequest(
            included: included ?? self.included,
            query: query ?? self.query
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - DraftPhotoCandidatesResponse
struct DraftPhotoCandidatesResponse: Codable, Equatable, Sendable {
    let candidates: [PhotoCandidate]

    enum CodingKeys: String, CodingKey {
        case candidates = "candidates"
    }
}

// MARK: DraftPhotoCandidatesResponse convenience initializers and mutators

extension DraftPhotoCandidatesResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(DraftPhotoCandidatesResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        candidates: [PhotoCandidate]? = nil
    ) -> DraftPhotoCandidatesResponse {
        return DraftPhotoCandidatesResponse(
            candidates: candidates ?? self.candidates
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - EbayApplyDriftRequest
struct EbayApplyDriftRequest: Codable, Equatable, Sendable {
    let fields: EbayApplyDriftRequestFields
    let productId: String

    enum CodingKeys: String, CodingKey {
        case fields = "fields"
        case productId = "productId"
    }
}

// MARK: EbayApplyDriftRequest convenience initializers and mutators

extension EbayApplyDriftRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(EbayApplyDriftRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        fields: EbayApplyDriftRequestFields? = nil,
        productId: String? = nil
    ) -> EbayApplyDriftRequest {
        return EbayApplyDriftRequest(
            fields: fields ?? self.fields,
            productId: productId ?? self.productId
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - EbayApplyDriftRequestFields
struct EbayApplyDriftRequestFields: Codable, Equatable, Sendable {
    let price: Double?
    let quantity: Int?
    let title: String?

    enum CodingKeys: String, CodingKey {
        case price = "price"
        case quantity = "quantity"
        case title = "title"
    }
}

// MARK: EbayApplyDriftRequestFields convenience initializers and mutators

extension EbayApplyDriftRequestFields {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(EbayApplyDriftRequestFields.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        price: Double?? = nil,
        quantity: Int?? = nil,
        title: String?? = nil
    ) -> EbayApplyDriftRequestFields {
        return EbayApplyDriftRequestFields(
            price: price ?? self.price,
            quantity: quantity ?? self.quantity,
            title: title ?? self.title
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - EbayApplyDriftResponse
struct EbayApplyDriftResponse: Codable, Equatable, Sendable {
    let applied: [String]
    let ok: Bool

    enum CodingKeys: String, CodingKey {
        case applied = "applied"
        case ok = "ok"
    }
}

// MARK: EbayApplyDriftResponse convenience initializers and mutators

extension EbayApplyDriftResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(EbayApplyDriftResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        applied: [String]? = nil,
        ok: Bool? = nil
    ) -> EbayApplyDriftResponse {
        return EbayApplyDriftResponse(
            applied: applied ?? self.applied,
            ok: ok ?? self.ok
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - EbayCheckDriftRequest
struct EbayCheckDriftRequest: Codable, Equatable, Sendable {
    let productId: String

    enum CodingKeys: String, CodingKey {
        case productId = "productId"
    }
}

// MARK: EbayCheckDriftRequest convenience initializers and mutators

extension EbayCheckDriftRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(EbayCheckDriftRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        productId: String? = nil
    ) -> EbayCheckDriftRequest {
        return EbayCheckDriftRequest(
            productId: productId ?? self.productId
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - EbayCheckDriftResponse
struct EbayCheckDriftResponse: Codable, Equatable, Sendable {
    let diff: [EbayCheckDriftResponseDiff]
    let ebayData: EbayData
    let hasDrift: Bool
    let wonniData: EbayCheckDriftResponseWonniData

    enum CodingKeys: String, CodingKey {
        case diff = "diff"
        case ebayData = "ebayData"
        case hasDrift = "hasDrift"
        case wonniData = "wonniData"
    }
}

// MARK: EbayCheckDriftResponse convenience initializers and mutators

extension EbayCheckDriftResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(EbayCheckDriftResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        diff: [EbayCheckDriftResponseDiff]? = nil,
        ebayData: EbayData? = nil,
        hasDrift: Bool? = nil,
        wonniData: EbayCheckDriftResponseWonniData? = nil
    ) -> EbayCheckDriftResponse {
        return EbayCheckDriftResponse(
            diff: diff ?? self.diff,
            ebayData: ebayData ?? self.ebayData,
            hasDrift: hasDrift ?? self.hasDrift,
            wonniData: wonniData ?? self.wonniData
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - EbayCheckDriftResponseDiff
struct EbayCheckDriftResponseDiff: Codable, Equatable, Sendable {
    let external: String
    let field: String
    let key: Key
    let value: Value
    let wonni: String

    enum CodingKeys: String, CodingKey {
        case external = "external"
        case field = "field"
        case key = "key"
        case value = "value"
        case wonni = "wonni"
    }
}

// MARK: EbayCheckDriftResponseDiff convenience initializers and mutators

extension EbayCheckDriftResponseDiff {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(EbayCheckDriftResponseDiff.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        external: String? = nil,
        field: String? = nil,
        key: Key? = nil,
        value: Value? = nil,
        wonni: String? = nil
    ) -> EbayCheckDriftResponseDiff {
        return EbayCheckDriftResponseDiff(
            external: external ?? self.external,
            field: field ?? self.field,
            key: key ?? self.key,
            value: value ?? self.value,
            wonni: wonni ?? self.wonni
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

enum Key: String, Codable, Equatable, Sendable {
    case price = "price"
    case quantity = "quantity"
    case title = "title"
}

enum Value: Codable, Equatable, Sendable {
    case double(Double)
    case string(String)

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let x = try? container.decode(Double.self) {
            self = .double(x)
            return
        }
        if let x = try? container.decode(String.self) {
            self = .string(x)
            return
        }
        throw DecodingError.typeMismatch(Value.self, DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Wrong type for Value"))
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .double(let x):
            try container.encode(x)
        case .string(let x):
            try container.encode(x)
        }
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - EbayData
struct EbayData: Codable, Equatable, Sendable {
    let listingId: String?
    let price: Double?
    let quantity: Double?
    let status: String
    let title: String?

    enum CodingKeys: String, CodingKey {
        case listingId = "listingId"
        case price = "price"
        case quantity = "quantity"
        case status = "status"
        case title = "title"
    }
}

// MARK: EbayData convenience initializers and mutators

extension EbayData {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(EbayData.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        listingId: String?? = nil,
        price: Double?? = nil,
        quantity: Double?? = nil,
        status: String? = nil,
        title: String?? = nil
    ) -> EbayData {
        return EbayData(
            listingId: listingId ?? self.listingId,
            price: price ?? self.price,
            quantity: quantity ?? self.quantity,
            status: status ?? self.status,
            title: title ?? self.title
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - EbayCheckDriftResponseWonniData
struct EbayCheckDriftResponseWonniData: Codable, Equatable, Sendable {
    let price: Double
    let quantity: Double
    let status: String
    let title: String

    enum CodingKeys: String, CodingKey {
        case price = "price"
        case quantity = "quantity"
        case status = "status"
        case title = "title"
    }
}

// MARK: EbayCheckDriftResponseWonniData convenience initializers and mutators

extension EbayCheckDriftResponseWonniData {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(EbayCheckDriftResponseWonniData.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        price: Double? = nil,
        quantity: Double? = nil,
        status: String? = nil,
        title: String? = nil
    ) -> EbayCheckDriftResponseWonniData {
        return EbayCheckDriftResponseWonniData(
            price: price ?? self.price,
            quantity: quantity ?? self.quantity,
            status: status ?? self.status,
            title: title ?? self.title
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - EbayCreateListingRequest
struct EbayCreateListingRequest: Codable, Equatable, Sendable {
    let productId: String
    let skipAutofill: Bool?
    let titleOverride: String?

    enum CodingKeys: String, CodingKey {
        case productId = "productId"
        case skipAutofill = "skipAutofill"
        case titleOverride = "titleOverride"
    }
}

// MARK: EbayCreateListingRequest convenience initializers and mutators

extension EbayCreateListingRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(EbayCreateListingRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        productId: String? = nil,
        skipAutofill: Bool?? = nil,
        titleOverride: String?? = nil
    ) -> EbayCreateListingRequest {
        return EbayCreateListingRequest(
            productId: productId ?? self.productId,
            skipAutofill: skipAutofill ?? self.skipAutofill,
            titleOverride: titleOverride ?? self.titleOverride
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - EbayCreateListingResponse
struct EbayCreateListingResponse: Codable, Equatable, Sendable {
    let inventoryItemGroupKey: String?
    let listingId: String
    let listingUrl: String
    let offerId: String?
    let renamedTo: String?
    let variantOfferIds: [String: String]?

    enum CodingKeys: String, CodingKey {
        case inventoryItemGroupKey = "inventoryItemGroupKey"
        case listingId = "listingId"
        case listingUrl = "listingUrl"
        case offerId = "offerId"
        case renamedTo = "renamedTo"
        case variantOfferIds = "variantOfferIds"
    }
}

// MARK: EbayCreateListingResponse convenience initializers and mutators

extension EbayCreateListingResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(EbayCreateListingResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        inventoryItemGroupKey: String?? = nil,
        listingId: String? = nil,
        listingUrl: String? = nil,
        offerId: String?? = nil,
        renamedTo: String?? = nil,
        variantOfferIds: [String: String]?? = nil
    ) -> EbayCreateListingResponse {
        return EbayCreateListingResponse(
            inventoryItemGroupKey: inventoryItemGroupKey ?? self.inventoryItemGroupKey,
            listingId: listingId ?? self.listingId,
            listingUrl: listingUrl ?? self.listingUrl,
            offerId: offerId ?? self.offerId,
            renamedTo: renamedTo ?? self.renamedTo,
            variantOfferIds: variantOfferIds ?? self.variantOfferIds
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - EbayDeleteListingRequest
struct EbayDeleteListingRequest: Codable, Equatable, Sendable {
    let productId: String

    enum CodingKeys: String, CodingKey {
        case productId = "productId"
    }
}

// MARK: EbayDeleteListingRequest convenience initializers and mutators

extension EbayDeleteListingRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(EbayDeleteListingRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        productId: String? = nil
    ) -> EbayDeleteListingRequest {
        return EbayDeleteListingRequest(
            productId: productId ?? self.productId
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - EbayDeleteListingResponse
struct EbayDeleteListingResponse: Codable, Equatable, Sendable {
    let ok: Bool

    enum CodingKeys: String, CodingKey {
        case ok = "ok"
    }
}

// MARK: EbayDeleteListingResponse convenience initializers and mutators

extension EbayDeleteListingResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(EbayDeleteListingResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        ok: Bool? = nil
    ) -> EbayDeleteListingResponse {
        return EbayDeleteListingResponse(
            ok: ok ?? self.ok
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - EbayGetListingRequest
struct EbayGetListingRequest: Codable, Equatable, Sendable {
    let productId: String

    enum CodingKeys: String, CodingKey {
        case productId = "productId"
    }
}

// MARK: EbayGetListingRequest convenience initializers and mutators

extension EbayGetListingRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(EbayGetListingRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        productId: String? = nil
    ) -> EbayGetListingRequest {
        return EbayGetListingRequest(
            productId: productId ?? self.productId
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - EbayGetListingResponse
struct EbayGetListingResponse: Codable, Equatable, Sendable {
    let group: EbayVariantGroup?
    let listingId: String?
    let productId: String
    let status: String
    let totalSold: Int

    enum CodingKeys: String, CodingKey {
        case group = "group"
        case listingId = "listingId"
        case productId = "productId"
        case status = "status"
        case totalSold = "totalSold"
    }
}

// MARK: EbayGetListingResponse convenience initializers and mutators

extension EbayGetListingResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(EbayGetListingResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        group: EbayVariantGroup?? = nil,
        listingId: String?? = nil,
        productId: String? = nil,
        status: String? = nil,
        totalSold: Int? = nil
    ) -> EbayGetListingResponse {
        return EbayGetListingResponse(
            group: group ?? self.group,
            listingId: listingId ?? self.listingId,
            productId: productId ?? self.productId,
            status: status ?? self.status,
            totalSold: totalSold ?? self.totalSold
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - EbayVariantGroup
struct EbayVariantGroup: Codable, Equatable, Sendable {
    let title: String?
    let variantSkus: [String]?
    let variesBy: [String]?

    enum CodingKeys: String, CodingKey {
        case title = "title"
        case variantSkus = "variantSkus"
        case variesBy = "variesBy"
    }
}

// MARK: EbayVariantGroup convenience initializers and mutators

extension EbayVariantGroup {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(EbayVariantGroup.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        title: String?? = nil,
        variantSkus: [String]?? = nil,
        variesBy: [String]?? = nil
    ) -> EbayVariantGroup {
        return EbayVariantGroup(
            title: title ?? self.title,
            variantSkus: variantSkus ?? self.variantSkus,
            variesBy: variesBy ?? self.variesBy
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - EbayImportListingRequest
struct EbayImportListingRequest: Codable, Equatable, Sendable {
    let itemId: String

    enum CodingKeys: String, CodingKey {
        case itemId = "itemId"
    }
}

// MARK: EbayImportListingRequest convenience initializers and mutators

extension EbayImportListingRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(EbayImportListingRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        itemId: String? = nil
    ) -> EbayImportListingRequest {
        return EbayImportListingRequest(
            itemId: itemId ?? self.itemId
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - EbayImportListingResponse
struct EbayImportListingResponse: Codable, Equatable, Sendable {
    let condition: String
    let description: String
    let imageUrls: [String]
    let price: Double
    let title: String

    enum CodingKeys: String, CodingKey {
        case condition = "condition"
        case description = "description"
        case imageUrls = "imageUrls"
        case price = "price"
        case title = "title"
    }
}

// MARK: EbayImportListingResponse convenience initializers and mutators

extension EbayImportListingResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(EbayImportListingResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        condition: String? = nil,
        description: String? = nil,
        imageUrls: [String]? = nil,
        price: Double? = nil,
        title: String? = nil
    ) -> EbayImportListingResponse {
        return EbayImportListingResponse(
            condition: condition ?? self.condition,
            description: description ?? self.description,
            imageUrls: imageUrls ?? self.imageUrls,
            price: price ?? self.price,
            title: title ?? self.title
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - EbayUpdateListingRequest
struct EbayUpdateListingRequest: Codable, Equatable, Sendable {
    let productId: String

    enum CodingKeys: String, CodingKey {
        case productId = "productId"
    }
}

// MARK: EbayUpdateListingRequest convenience initializers and mutators

extension EbayUpdateListingRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(EbayUpdateListingRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        productId: String? = nil
    ) -> EbayUpdateListingRequest {
        return EbayUpdateListingRequest(
            productId: productId ?? self.productId
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - EbayUpdateListingResponse
struct EbayUpdateListingResponse: Codable, Equatable, Sendable {
    let listingId: String?
    let platform: EbayUpdateListingResponsePlatform
    let productId: String
    let status: EbayUpdateListingResponseStatus

    enum CodingKeys: String, CodingKey {
        case listingId = "listingId"
        case platform = "platform"
        case productId = "productId"
        case status = "status"
    }
}

// MARK: EbayUpdateListingResponse convenience initializers and mutators

extension EbayUpdateListingResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(EbayUpdateListingResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        listingId: String?? = nil,
        platform: EbayUpdateListingResponsePlatform? = nil,
        productId: String? = nil,
        status: EbayUpdateListingResponseStatus? = nil
    ) -> EbayUpdateListingResponse {
        return EbayUpdateListingResponse(
            listingId: listingId ?? self.listingId,
            platform: platform ?? self.platform,
            productId: productId ?? self.productId,
            status: status ?? self.status
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

enum EbayUpdateListingResponsePlatform: String, Codable, Equatable, Sendable {
    case ebay = "ebay"
    case etsy = "etsy"
    case mercari = "mercari"
    case tiktok = "tiktok"
    case wonni = "wonni"
}

enum EbayUpdateListingResponseStatus: String, Codable, Equatable, Sendable {
    case active = "active"
    case error = "error"
    case inactive = "inactive"
    case none = "none"
    case sold = "sold"
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - EnrichListingRequest
struct EnrichListingRequest: Codable, Equatable, Sendable {
    let hints: Hints?
    let images: [String]?
    let mode: EnrichListingRequestMode
    let fillBlanksOnly: Bool?
    let persist: Bool?
    let productId: String?

    enum CodingKeys: String, CodingKey {
        case hints = "hints"
        case images = "images"
        case mode = "mode"
        case fillBlanksOnly = "fillBlanksOnly"
        case persist = "persist"
        case productId = "productId"
    }
}

// MARK: EnrichListingRequest convenience initializers and mutators

extension EnrichListingRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(EnrichListingRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        hints: Hints?? = nil,
        images: [String]?? = nil,
        mode: EnrichListingRequestMode? = nil,
        fillBlanksOnly: Bool?? = nil,
        persist: Bool?? = nil,
        productId: String?? = nil
    ) -> EnrichListingRequest {
        return EnrichListingRequest(
            hints: hints ?? self.hints,
            images: images ?? self.images,
            mode: mode ?? self.mode,
            fillBlanksOnly: fillBlanksOnly ?? self.fillBlanksOnly,
            persist: persist ?? self.persist,
            productId: productId ?? self.productId
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - Hints
struct Hints: Codable, Equatable, Sendable {
    let description: String?
    let price: Double?
    let title: String?

    enum CodingKeys: String, CodingKey {
        case description = "description"
        case price = "price"
        case title = "title"
    }
}

// MARK: Hints convenience initializers and mutators

extension Hints {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(Hints.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        description: String?? = nil,
        price: Double?? = nil,
        title: String?? = nil
    ) -> Hints {
        return Hints(
            description: description ?? self.description,
            price: price ?? self.price,
            title: title ?? self.title
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

enum EnrichListingRequestMode: String, Codable, Equatable, Sendable {
    case draft = "draft"
    case product = "product"
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - EnrichListingResponse
struct EnrichListingResponse: Codable, Equatable, Sendable {
    let aiModel: String
    let aiPromptVersion: String
    let applied: [String]
    let proposals: Proposals
    let suggested: Suggested
    let writes: Writes

    enum CodingKeys: String, CodingKey {
        case aiModel = "aiModel"
        case aiPromptVersion = "aiPromptVersion"
        case applied = "applied"
        case proposals = "proposals"
        case suggested = "suggested"
        case writes = "writes"
    }
}

// MARK: EnrichListingResponse convenience initializers and mutators

extension EnrichListingResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(EnrichListingResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        aiModel: String? = nil,
        aiPromptVersion: String? = nil,
        applied: [String]? = nil,
        proposals: Proposals? = nil,
        suggested: Suggested? = nil,
        writes: Writes? = nil
    ) -> EnrichListingResponse {
        return EnrichListingResponse(
            aiModel: aiModel ?? self.aiModel,
            aiPromptVersion: aiPromptVersion ?? self.aiPromptVersion,
            applied: applied ?? self.applied,
            proposals: proposals ?? self.proposals,
            suggested: suggested ?? self.suggested,
            writes: writes ?? self.writes
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - Proposals
struct Proposals: Codable, Equatable, Sendable {
    let description: String?
    let title: String?

    enum CodingKeys: String, CodingKey {
        case description = "description"
        case title = "title"
    }
}

// MARK: Proposals convenience initializers and mutators

extension Proposals {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(Proposals.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        description: String?? = nil,
        title: String?? = nil
    ) -> Proposals {
        return Proposals(
            description: description ?? self.description,
            title: title ?? self.title
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - Suggested
struct Suggested: Codable, Equatable, Sendable {
    let brand: String?
    let category: String?
    let condition: Condition?
    let confidence: Double?
    let description: String?
    let grade: String?
    let gradeCertNumber: String?
    let grader: String?
    let heightIn: Double?
    let itemSpecifics: [String: String]?
    let lengthIn: Double?
    let shortTitle: String?
    let suggestedPrice: Double?
    let tags: [String]?
    let title: String?
    let weightOz: Double?
    let widthIn: Double?

    enum CodingKeys: String, CodingKey {
        case brand = "brand"
        case category = "category"
        case condition = "condition"
        case confidence = "confidence"
        case description = "description"
        case grade = "grade"
        case gradeCertNumber = "gradeCertNumber"
        case grader = "grader"
        case heightIn = "heightIn"
        case itemSpecifics = "itemSpecifics"
        case lengthIn = "lengthIn"
        case shortTitle = "shortTitle"
        case suggestedPrice = "suggestedPrice"
        case tags = "tags"
        case title = "title"
        case weightOz = "weightOz"
        case widthIn = "widthIn"
    }
}

// MARK: Suggested convenience initializers and mutators

extension Suggested {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(Suggested.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        brand: String?? = nil,
        category: String?? = nil,
        condition: Condition?? = nil,
        confidence: Double?? = nil,
        description: String?? = nil,
        grade: String?? = nil,
        gradeCertNumber: String?? = nil,
        grader: String?? = nil,
        heightIn: Double?? = nil,
        itemSpecifics: [String: String]?? = nil,
        lengthIn: Double?? = nil,
        shortTitle: String?? = nil,
        suggestedPrice: Double?? = nil,
        tags: [String]?? = nil,
        title: String?? = nil,
        weightOz: Double?? = nil,
        widthIn: Double?? = nil
    ) -> Suggested {
        return Suggested(
            brand: brand ?? self.brand,
            category: category ?? self.category,
            condition: condition ?? self.condition,
            confidence: confidence ?? self.confidence,
            description: description ?? self.description,
            grade: grade ?? self.grade,
            gradeCertNumber: gradeCertNumber ?? self.gradeCertNumber,
            grader: grader ?? self.grader,
            heightIn: heightIn ?? self.heightIn,
            itemSpecifics: itemSpecifics ?? self.itemSpecifics,
            lengthIn: lengthIn ?? self.lengthIn,
            shortTitle: shortTitle ?? self.shortTitle,
            suggestedPrice: suggestedPrice ?? self.suggestedPrice,
            tags: tags ?? self.tags,
            title: title ?? self.title,
            weightOz: weightOz ?? self.weightOz,
            widthIn: widthIn ?? self.widthIn
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - Writes
struct Writes: Codable, Equatable, Sendable {
    let brand: String?
    let category: String?
    let condition: Condition?
    let confidence: Double?
    let description: String?
    let grade: String?
    let gradeCertNumber: String?
    let grader: String?
    let heightIn: Double?
    let itemSpecifics: [String: String]?
    let lengthIn: Double?
    let shortTitle: String?
    let suggestedPrice: Double?
    let tags: [String]?
    let title: String?
    let weightOz: Double?
    let widthIn: Double?

    enum CodingKeys: String, CodingKey {
        case brand = "brand"
        case category = "category"
        case condition = "condition"
        case confidence = "confidence"
        case description = "description"
        case grade = "grade"
        case gradeCertNumber = "gradeCertNumber"
        case grader = "grader"
        case heightIn = "heightIn"
        case itemSpecifics = "itemSpecifics"
        case lengthIn = "lengthIn"
        case shortTitle = "shortTitle"
        case suggestedPrice = "suggestedPrice"
        case tags = "tags"
        case title = "title"
        case weightOz = "weightOz"
        case widthIn = "widthIn"
    }
}

// MARK: Writes convenience initializers and mutators

extension Writes {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(Writes.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        brand: String?? = nil,
        category: String?? = nil,
        condition: Condition?? = nil,
        confidence: Double?? = nil,
        description: String?? = nil,
        grade: String?? = nil,
        gradeCertNumber: String?? = nil,
        grader: String?? = nil,
        heightIn: Double?? = nil,
        itemSpecifics: [String: String]?? = nil,
        lengthIn: Double?? = nil,
        shortTitle: String?? = nil,
        suggestedPrice: Double?? = nil,
        tags: [String]?? = nil,
        title: String?? = nil,
        weightOz: Double?? = nil,
        widthIn: Double?? = nil
    ) -> Writes {
        return Writes(
            brand: brand ?? self.brand,
            category: category ?? self.category,
            condition: condition ?? self.condition,
            confidence: confidence ?? self.confidence,
            description: description ?? self.description,
            grade: grade ?? self.grade,
            gradeCertNumber: gradeCertNumber ?? self.gradeCertNumber,
            grader: grader ?? self.grader,
            heightIn: heightIn ?? self.heightIn,
            itemSpecifics: itemSpecifics ?? self.itemSpecifics,
            lengthIn: lengthIn ?? self.lengthIn,
            shortTitle: shortTitle ?? self.shortTitle,
            suggestedPrice: suggestedPrice ?? self.suggestedPrice,
            tags: tags ?? self.tags,
            title: title ?? self.title,
            weightOz: weightOz ?? self.weightOz,
            widthIn: widthIn ?? self.widthIn
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - EtsyCheckShopSetupRequest
struct EtsyCheckShopSetupRequest: Codable, Equatable, Sendable {
    let credentialSet: String?

    enum CodingKeys: String, CodingKey {
        case credentialSet = "credentialSet"
    }
}

// MARK: EtsyCheckShopSetupRequest convenience initializers and mutators

extension EtsyCheckShopSetupRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(EtsyCheckShopSetupRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        credentialSet: String?? = nil
    ) -> EtsyCheckShopSetupRequest {
        return EtsyCheckShopSetupRequest(
            credentialSet: credentialSet ?? self.credentialSet
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - EtsyCheckShopSetupResponse
struct EtsyCheckShopSetupResponse: Codable, Equatable, Sendable {
    let hasReturnPolicy: Bool
    let hasShippingProfile: Bool

    enum CodingKeys: String, CodingKey {
        case hasReturnPolicy = "hasReturnPolicy"
        case hasShippingProfile = "hasShippingProfile"
    }
}

// MARK: EtsyCheckShopSetupResponse convenience initializers and mutators

extension EtsyCheckShopSetupResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(EtsyCheckShopSetupResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        hasReturnPolicy: Bool? = nil,
        hasShippingProfile: Bool? = nil
    ) -> EtsyCheckShopSetupResponse {
        return EtsyCheckShopSetupResponse(
            hasReturnPolicy: hasReturnPolicy ?? self.hasReturnPolicy,
            hasShippingProfile: hasShippingProfile ?? self.hasShippingProfile
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - EtsyCreateListingRequest
struct EtsyCreateListingRequest: Codable, Equatable, Sendable {
    let credentialSet: String?
    let isSupply: Bool?
    let productId: String
    let returnPolicyId: ID?
    let shippingProfileId: ID?
    let taxonomyId: ID?
    let whenMade: String?
    let whoMade: WhoMade?

    enum CodingKeys: String, CodingKey {
        case credentialSet = "credentialSet"
        case isSupply = "isSupply"
        case productId = "productId"
        case returnPolicyId = "returnPolicyId"
        case shippingProfileId = "shippingProfileId"
        case taxonomyId = "taxonomyId"
        case whenMade = "whenMade"
        case whoMade = "whoMade"
    }
}

// MARK: EtsyCreateListingRequest convenience initializers and mutators

extension EtsyCreateListingRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(EtsyCreateListingRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        credentialSet: String?? = nil,
        isSupply: Bool?? = nil,
        productId: String? = nil,
        returnPolicyId: ID?? = nil,
        shippingProfileId: ID?? = nil,
        taxonomyId: ID?? = nil,
        whenMade: String?? = nil,
        whoMade: WhoMade?? = nil
    ) -> EtsyCreateListingRequest {
        return EtsyCreateListingRequest(
            credentialSet: credentialSet ?? self.credentialSet,
            isSupply: isSupply ?? self.isSupply,
            productId: productId ?? self.productId,
            returnPolicyId: returnPolicyId ?? self.returnPolicyId,
            shippingProfileId: shippingProfileId ?? self.shippingProfileId,
            taxonomyId: taxonomyId ?? self.taxonomyId,
            whenMade: whenMade ?? self.whenMade,
            whoMade: whoMade ?? self.whoMade
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

enum ID: Codable, Equatable, Sendable {
    case double(Double)
    case string(String)
    case null

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let x = try? container.decode(Double.self) {
            self = .double(x)
            return
        }
        if let x = try? container.decode(String.self) {
            self = .string(x)
            return
        }
        if container.decodeNil() {
            self = .null
            return
        }
        throw DecodingError.typeMismatch(ID.self, DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Wrong type for ID"))
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .double(let x):
            try container.encode(x)
        case .string(let x):
            try container.encode(x)
        case .null:
            try container.encodeNil()
        }
    }
}

enum WhoMade: String, Codable, Equatable, Sendable {
    case collective = "collective"
    case iDid = "i_did"
    case someoneElse = "someone_else"
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - EtsyCreateListingResponse
struct EtsyCreateListingResponse: Codable, Equatable, Sendable {
    let draft: Bool?
    let listingId: String
    let success: Bool

    enum CodingKeys: String, CodingKey {
        case draft = "draft"
        case listingId = "listingId"
        case success = "success"
    }
}

// MARK: EtsyCreateListingResponse convenience initializers and mutators

extension EtsyCreateListingResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(EtsyCreateListingResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        draft: Bool?? = nil,
        listingId: String? = nil,
        success: Bool? = nil
    ) -> EtsyCreateListingResponse {
        return EtsyCreateListingResponse(
            draft: draft ?? self.draft,
            listingId: listingId ?? self.listingId,
            success: success ?? self.success
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - EtsyDeleteListingRequest
struct EtsyDeleteListingRequest: Codable, Equatable, Sendable {
    let credentialSet: String?
    let productId: String

    enum CodingKeys: String, CodingKey {
        case credentialSet = "credentialSet"
        case productId = "productId"
    }
}

// MARK: EtsyDeleteListingRequest convenience initializers and mutators

extension EtsyDeleteListingRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(EtsyDeleteListingRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        credentialSet: String?? = nil,
        productId: String? = nil
    ) -> EtsyDeleteListingRequest {
        return EtsyDeleteListingRequest(
            credentialSet: credentialSet ?? self.credentialSet,
            productId: productId ?? self.productId
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - EtsyDeleteListingResponse
struct EtsyDeleteListingResponse: Codable, Equatable, Sendable {
    let success: Bool

    enum CodingKeys: String, CodingKey {
        case success = "success"
    }
}

// MARK: EtsyDeleteListingResponse convenience initializers and mutators

extension EtsyDeleteListingResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(EtsyDeleteListingResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        success: Bool? = nil
    ) -> EtsyDeleteListingResponse {
        return EtsyDeleteListingResponse(
            success: success ?? self.success
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - EtsyImportPullSyncRequest
struct EtsyImportPullSyncRequest: Codable, Equatable, Sendable {
    let credentialSet: String?
    let fields: EtsyImportPullSyncRequestFields
    let productId: String

    enum CodingKeys: String, CodingKey {
        case credentialSet = "credentialSet"
        case fields = "fields"
        case productId = "productId"
    }
}

// MARK: EtsyImportPullSyncRequest convenience initializers and mutators

extension EtsyImportPullSyncRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(EtsyImportPullSyncRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        credentialSet: String?? = nil,
        fields: EtsyImportPullSyncRequestFields? = nil,
        productId: String? = nil
    ) -> EtsyImportPullSyncRequest {
        return EtsyImportPullSyncRequest(
            credentialSet: credentialSet ?? self.credentialSet,
            fields: fields ?? self.fields,
            productId: productId ?? self.productId
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - EtsyImportPullSyncRequestFields
struct EtsyImportPullSyncRequestFields: Codable, Equatable, Sendable {
    let price: Double?
    let quantity: Int?
    let title: String?

    enum CodingKeys: String, CodingKey {
        case price = "price"
        case quantity = "quantity"
        case title = "title"
    }
}

// MARK: EtsyImportPullSyncRequestFields convenience initializers and mutators

extension EtsyImportPullSyncRequestFields {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(EtsyImportPullSyncRequestFields.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        price: Double?? = nil,
        quantity: Int?? = nil,
        title: String?? = nil
    ) -> EtsyImportPullSyncRequestFields {
        return EtsyImportPullSyncRequestFields(
            price: price ?? self.price,
            quantity: quantity ?? self.quantity,
            title: title ?? self.title
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - EtsyImportPullSyncResponse
struct EtsyImportPullSyncResponse: Codable, Equatable, Sendable {
    let success: Bool

    enum CodingKeys: String, CodingKey {
        case success = "success"
    }
}

// MARK: EtsyImportPullSyncResponse convenience initializers and mutators

extension EtsyImportPullSyncResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(EtsyImportPullSyncResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        success: Bool? = nil
    ) -> EtsyImportPullSyncResponse {
        return EtsyImportPullSyncResponse(
            success: success ?? self.success
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - EtsyPullSyncRequest
struct EtsyPullSyncRequest: Codable, Equatable, Sendable {
    let credentialSet: String?
    let productId: String

    enum CodingKeys: String, CodingKey {
        case credentialSet = "credentialSet"
        case productId = "productId"
    }
}

// MARK: EtsyPullSyncRequest convenience initializers and mutators

extension EtsyPullSyncRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(EtsyPullSyncRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        credentialSet: String?? = nil,
        productId: String? = nil
    ) -> EtsyPullSyncRequest {
        return EtsyPullSyncRequest(
            credentialSet: credentialSet ?? self.credentialSet,
            productId: productId ?? self.productId
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - EtsyPullSyncResponse
struct EtsyPullSyncResponse: Codable, Equatable, Sendable {
    let diff: [EtsyPullSyncResponseDiff]
    let etsyData: EtsyData
    let hasDrift: Bool
    let wonniData: EtsyPullSyncResponseWonniData

    enum CodingKeys: String, CodingKey {
        case diff = "diff"
        case etsyData = "etsyData"
        case hasDrift = "hasDrift"
        case wonniData = "wonniData"
    }
}

// MARK: EtsyPullSyncResponse convenience initializers and mutators

extension EtsyPullSyncResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(EtsyPullSyncResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        diff: [EtsyPullSyncResponseDiff]? = nil,
        etsyData: EtsyData? = nil,
        hasDrift: Bool? = nil,
        wonniData: EtsyPullSyncResponseWonniData? = nil
    ) -> EtsyPullSyncResponse {
        return EtsyPullSyncResponse(
            diff: diff ?? self.diff,
            etsyData: etsyData ?? self.etsyData,
            hasDrift: hasDrift ?? self.hasDrift,
            wonniData: wonniData ?? self.wonniData
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - EtsyPullSyncResponseDiff
struct EtsyPullSyncResponseDiff: Codable, Equatable, Sendable {
    let external: String
    let field: String
    let key: Key
    let value: Value
    let wonni: String

    enum CodingKeys: String, CodingKey {
        case external = "external"
        case field = "field"
        case key = "key"
        case value = "value"
        case wonni = "wonni"
    }
}

// MARK: EtsyPullSyncResponseDiff convenience initializers and mutators

extension EtsyPullSyncResponseDiff {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(EtsyPullSyncResponseDiff.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        external: String? = nil,
        field: String? = nil,
        key: Key? = nil,
        value: Value? = nil,
        wonni: String? = nil
    ) -> EtsyPullSyncResponseDiff {
        return EtsyPullSyncResponseDiff(
            external: external ?? self.external,
            field: field ?? self.field,
            key: key ?? self.key,
            value: value ?? self.value,
            wonni: wonni ?? self.wonni
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - EtsyData
struct EtsyData: Codable, Equatable, Sendable {
    let listingId: String
    let price: Double?
    let quantity: Double?
    let status: String
    let title: String?

    enum CodingKeys: String, CodingKey {
        case listingId = "listingId"
        case price = "price"
        case quantity = "quantity"
        case status = "status"
        case title = "title"
    }
}

// MARK: EtsyData convenience initializers and mutators

extension EtsyData {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(EtsyData.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        listingId: String? = nil,
        price: Double?? = nil,
        quantity: Double?? = nil,
        status: String? = nil,
        title: String?? = nil
    ) -> EtsyData {
        return EtsyData(
            listingId: listingId ?? self.listingId,
            price: price ?? self.price,
            quantity: quantity ?? self.quantity,
            status: status ?? self.status,
            title: title ?? self.title
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - EtsyPullSyncResponseWonniData
struct EtsyPullSyncResponseWonniData: Codable, Equatable, Sendable {
    let price: Double
    let quantity: Double
    let status: String
    let title: String

    enum CodingKeys: String, CodingKey {
        case price = "price"
        case quantity = "quantity"
        case status = "status"
        case title = "title"
    }
}

// MARK: EtsyPullSyncResponseWonniData convenience initializers and mutators

extension EtsyPullSyncResponseWonniData {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(EtsyPullSyncResponseWonniData.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        price: Double? = nil,
        quantity: Double? = nil,
        status: String? = nil,
        title: String? = nil
    ) -> EtsyPullSyncResponseWonniData {
        return EtsyPullSyncResponseWonniData(
            price: price ?? self.price,
            quantity: quantity ?? self.quantity,
            status: status ?? self.status,
            title: title ?? self.title
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - EtsyUpdateListingRequest
struct EtsyUpdateListingRequest: Codable, Equatable, Sendable {
    let credentialSet: String?
    let productId: String

    enum CodingKeys: String, CodingKey {
        case credentialSet = "credentialSet"
        case productId = "productId"
    }
}

// MARK: EtsyUpdateListingRequest convenience initializers and mutators

extension EtsyUpdateListingRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(EtsyUpdateListingRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        credentialSet: String?? = nil,
        productId: String? = nil
    ) -> EtsyUpdateListingRequest {
        return EtsyUpdateListingRequest(
            credentialSet: credentialSet ?? self.credentialSet,
            productId: productId ?? self.productId
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - EtsyUpdateListingResponse
struct EtsyUpdateListingResponse: Codable, Equatable, Sendable {
    let success: Bool

    enum CodingKeys: String, CodingKey {
        case success = "success"
    }
}

// MARK: EtsyUpdateListingResponse convenience initializers and mutators

extension EtsyUpdateListingResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(EtsyUpdateListingResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        success: Bool? = nil
    ) -> EtsyUpdateListingResponse {
        return EtsyUpdateListingResponse(
            success: success ?? self.success
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - FacebookListingStateRequest
struct FacebookListingStateRequest: Codable, Equatable, Sendable {
    let action: FacebookListingStateRequestAction
    let facebookId: String?
    let productId: String

    enum CodingKeys: String, CodingKey {
        case action = "action"
        case facebookId = "facebookId"
        case productId = "productId"
    }
}

// MARK: FacebookListingStateRequest convenience initializers and mutators

extension FacebookListingStateRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(FacebookListingStateRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        action: FacebookListingStateRequestAction? = nil,
        facebookId: String?? = nil,
        productId: String? = nil
    ) -> FacebookListingStateRequest {
        return FacebookListingStateRequest(
            action: action ?? self.action,
            facebookId: facebookId ?? self.facebookId,
            productId: productId ?? self.productId
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

enum FacebookListingStateRequestAction: String, Codable, Equatable, Sendable {
    case posted = "posted"
    case unlink = "unlink"
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - FacebookListingStateResponse
struct FacebookListingStateResponse: Codable, Equatable, Sendable {
    let productId: String
    let status: String?

    enum CodingKeys: String, CodingKey {
        case productId = "productId"
        case status = "status"
    }
}

// MARK: FacebookListingStateResponse convenience initializers and mutators

extension FacebookListingStateResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(FacebookListingStateResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        productId: String? = nil,
        status: String?? = nil
    ) -> FacebookListingStateResponse {
        return FacebookListingStateResponse(
            productId: productId ?? self.productId,
            status: status ?? self.status
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - GenerateListingPhotoRequest
struct GenerateListingPhotoRequest: Codable, Equatable, Sendable {
    let bundleItems: [String]?
    let condition: Condition?
    let title: String

    enum CodingKeys: String, CodingKey {
        case bundleItems = "bundleItems"
        case condition = "condition"
        case title = "title"
    }
}

// MARK: GenerateListingPhotoRequest convenience initializers and mutators

extension GenerateListingPhotoRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(GenerateListingPhotoRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        bundleItems: [String]?? = nil,
        condition: Condition?? = nil,
        title: String? = nil
    ) -> GenerateListingPhotoRequest {
        return GenerateListingPhotoRequest(
            bundleItems: bundleItems ?? self.bundleItems,
            condition: condition ?? self.condition,
            title: title ?? self.title
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - GenerateListingPhotoResponse
struct GenerateListingPhotoResponse: Codable, Equatable, Sendable {
    let url: String?

    enum CodingKeys: String, CodingKey {
        case url = "url"
    }
}

// MARK: GenerateListingPhotoResponse convenience initializers and mutators

extension GenerateListingPhotoResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(GenerateListingPhotoResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        url: String?? = nil
    ) -> GenerateListingPhotoResponse {
        return GenerateListingPhotoResponse(
            url: url ?? self.url
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - GetEtsyCategoriesRequest
struct GetEtsyCategoriesRequest: Codable, Equatable, Sendable {
    let credentialSet: String?

    enum CodingKeys: String, CodingKey {
        case credentialSet = "credentialSet"
    }
}

// MARK: GetEtsyCategoriesRequest convenience initializers and mutators

extension GetEtsyCategoriesRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(GetEtsyCategoriesRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        credentialSet: String?? = nil
    ) -> GetEtsyCategoriesRequest {
        return GetEtsyCategoriesRequest(
            credentialSet: credentialSet ?? self.credentialSet
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - GetEtsyCategoriesResponse
struct GetEtsyCategoriesResponse: Codable, Equatable, Sendable {
    let categories: [GetEtsyCategoriesResponseCategory]

    enum CodingKeys: String, CodingKey {
        case categories = "categories"
    }
}

// MARK: GetEtsyCategoriesResponse convenience initializers and mutators

extension GetEtsyCategoriesResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(GetEtsyCategoriesResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        categories: [GetEtsyCategoriesResponseCategory]? = nil
    ) -> GetEtsyCategoriesResponse {
        return GetEtsyCategoriesResponse(
            categories: categories ?? self.categories
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - GetEtsyCategoriesResponseCategory
struct GetEtsyCategoriesResponseCategory: Codable, Equatable, Sendable {
    let id: Double
    let name: String

    enum CodingKeys: String, CodingKey {
        case id = "id"
        case name = "name"
    }
}

// MARK: GetEtsyCategoriesResponseCategory convenience initializers and mutators

extension GetEtsyCategoriesResponseCategory {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(GetEtsyCategoriesResponseCategory.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        id: Double? = nil,
        name: String? = nil
    ) -> GetEtsyCategoriesResponseCategory {
        return GetEtsyCategoriesResponseCategory(
            id: id ?? self.id,
            name: name ?? self.name
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - GetEtsyReturnPoliciesRequest
struct GetEtsyReturnPoliciesRequest: Codable, Equatable, Sendable {
    let credentialSet: String?

    enum CodingKeys: String, CodingKey {
        case credentialSet = "credentialSet"
    }
}

// MARK: GetEtsyReturnPoliciesRequest convenience initializers and mutators

extension GetEtsyReturnPoliciesRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(GetEtsyReturnPoliciesRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        credentialSet: String?? = nil
    ) -> GetEtsyReturnPoliciesRequest {
        return GetEtsyReturnPoliciesRequest(
            credentialSet: credentialSet ?? self.credentialSet
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - GetEtsyReturnPoliciesResponse
struct GetEtsyReturnPoliciesResponse: Codable, Equatable, Sendable {
    let policies: [Policy]

    enum CodingKeys: String, CodingKey {
        case policies = "policies"
    }
}

// MARK: GetEtsyReturnPoliciesResponse convenience initializers and mutators

extension GetEtsyReturnPoliciesResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(GetEtsyReturnPoliciesResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        policies: [Policy]? = nil
    ) -> GetEtsyReturnPoliciesResponse {
        return GetEtsyReturnPoliciesResponse(
            policies: policies ?? self.policies
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - Policy
struct Policy: Codable, Equatable, Sendable {
    let id: Value
    let name: String

    enum CodingKeys: String, CodingKey {
        case id = "id"
        case name = "name"
    }
}

// MARK: Policy convenience initializers and mutators

extension Policy {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(Policy.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        id: Value? = nil,
        name: String? = nil
    ) -> Policy {
        return Policy(
            id: id ?? self.id,
            name: name ?? self.name
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - GetEtsyShippingProfilesRequest
struct GetEtsyShippingProfilesRequest: Codable, Equatable, Sendable {
    let credentialSet: String?

    enum CodingKeys: String, CodingKey {
        case credentialSet = "credentialSet"
    }
}

// MARK: GetEtsyShippingProfilesRequest convenience initializers and mutators

extension GetEtsyShippingProfilesRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(GetEtsyShippingProfilesRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        credentialSet: String?? = nil
    ) -> GetEtsyShippingProfilesRequest {
        return GetEtsyShippingProfilesRequest(
            credentialSet: credentialSet ?? self.credentialSet
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - GetEtsyShippingProfilesResponse
struct GetEtsyShippingProfilesResponse: Codable, Equatable, Sendable {
    let profiles: [Profile]

    enum CodingKeys: String, CodingKey {
        case profiles = "profiles"
    }
}

// MARK: GetEtsyShippingProfilesResponse convenience initializers and mutators

extension GetEtsyShippingProfilesResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(GetEtsyShippingProfilesResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        profiles: [Profile]? = nil
    ) -> GetEtsyShippingProfilesResponse {
        return GetEtsyShippingProfilesResponse(
            profiles: profiles ?? self.profiles
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - Profile
struct Profile: Codable, Equatable, Sendable {
    let id: Value
    let title: String

    enum CodingKeys: String, CodingKey {
        case id = "id"
        case title = "title"
    }
}

// MARK: Profile convenience initializers and mutators

extension Profile {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(Profile.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        id: Value? = nil,
        title: String? = nil
    ) -> Profile {
        return Profile(
            id: id ?? self.id,
            title: title ?? self.title
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - GetOrderTakeHomeRequest
struct GetOrderTakeHomeRequest: Codable, Equatable, Sendable {
    let platform: GetOrderTakeHomeRequestPlatform?
    let platformOrderId: String?
    let saleId: String?

    enum CodingKeys: String, CodingKey {
        case platform = "platform"
        case platformOrderId = "platformOrderId"
        case saleId = "saleId"
    }
}

// MARK: GetOrderTakeHomeRequest convenience initializers and mutators

extension GetOrderTakeHomeRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(GetOrderTakeHomeRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        platform: GetOrderTakeHomeRequestPlatform?? = nil,
        platformOrderId: String?? = nil,
        saleId: String?? = nil
    ) -> GetOrderTakeHomeRequest {
        return GetOrderTakeHomeRequest(
            platform: platform ?? self.platform,
            platformOrderId: platformOrderId ?? self.platformOrderId,
            saleId: saleId ?? self.saleId
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

enum GetOrderTakeHomeRequestPlatform: String, Codable, Equatable, Sendable {
    case ebay = "ebay"
    case etsy = "etsy"
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - GetOrderTakeHomeResponse
struct GetOrderTakeHomeResponse: Codable, Equatable, Sendable {
    let fees: Double?
    let provisional: Bool
    let shippingLabelCost: Double?
    let takeHome: Double?

    enum CodingKeys: String, CodingKey {
        case fees = "fees"
        case provisional = "provisional"
        case shippingLabelCost = "shippingLabelCost"
        case takeHome = "takeHome"
    }
}

// MARK: GetOrderTakeHomeResponse convenience initializers and mutators

extension GetOrderTakeHomeResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(GetOrderTakeHomeResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        fees: Double?? = nil,
        provisional: Bool? = nil,
        shippingLabelCost: Double?? = nil,
        takeHome: Double?? = nil
    ) -> GetOrderTakeHomeResponse {
        return GetOrderTakeHomeResponse(
            fees: fees ?? self.fees,
            provisional: provisional ?? self.provisional,
            shippingLabelCost: shippingLabelCost ?? self.shippingLabelCost,
            takeHome: takeHome ?? self.takeHome
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - GetTiktokCategoriesResponse
struct GetTiktokCategoriesResponse: Codable, Equatable, Sendable {
    let categories: [GetTiktokCategoriesResponseCategory]

    enum CodingKeys: String, CodingKey {
        case categories = "categories"
    }
}

// MARK: GetTiktokCategoriesResponse convenience initializers and mutators

extension GetTiktokCategoriesResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(GetTiktokCategoriesResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        categories: [GetTiktokCategoriesResponseCategory]? = nil
    ) -> GetTiktokCategoriesResponse {
        return GetTiktokCategoriesResponse(
            categories: categories ?? self.categories
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - GetTiktokCategoriesResponseCategory
struct GetTiktokCategoriesResponseCategory: Codable, Equatable, Sendable {
    let id: String
    let name: String

    enum CodingKeys: String, CodingKey {
        case id = "id"
        case name = "name"
    }
}

// MARK: GetTiktokCategoriesResponseCategory convenience initializers and mutators

extension GetTiktokCategoriesResponseCategory {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(GetTiktokCategoriesResponseCategory.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        id: String? = nil,
        name: String? = nil
    ) -> GetTiktokCategoriesResponseCategory {
        return GetTiktokCategoriesResponseCategory(
            id: id ?? self.id,
            name: name ?? self.name
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - ImportMercariPullSyncRequest
struct ImportMercariPullSyncRequest: Codable, Equatable, Sendable {
    let fields: [Field]
    let productId: String
    let scraped: ImportMercariPullSyncRequestScraped

    enum CodingKeys: String, CodingKey {
        case fields = "fields"
        case productId = "productId"
        case scraped = "scraped"
    }
}

// MARK: ImportMercariPullSyncRequest convenience initializers and mutators

extension ImportMercariPullSyncRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(ImportMercariPullSyncRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        fields: [Field]? = nil,
        productId: String? = nil,
        scraped: ImportMercariPullSyncRequestScraped? = nil
    ) -> ImportMercariPullSyncRequest {
        return ImportMercariPullSyncRequest(
            fields: fields ?? self.fields,
            productId: productId ?? self.productId,
            scraped: scraped ?? self.scraped
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - ImportMercariPullSyncRequestScraped
struct ImportMercariPullSyncRequestScraped: Codable, Equatable, Sendable {
    let description: String?
    let photoUrls: [String]?
    let price: Double?
    let status: String?
    let title: String?

    enum CodingKeys: String, CodingKey {
        case description = "description"
        case photoUrls = "photoUrls"
        case price = "price"
        case status = "status"
        case title = "title"
    }
}

// MARK: ImportMercariPullSyncRequestScraped convenience initializers and mutators

extension ImportMercariPullSyncRequestScraped {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(ImportMercariPullSyncRequestScraped.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        description: String?? = nil,
        photoUrls: [String]?? = nil,
        price: Double?? = nil,
        status: String?? = nil,
        title: String?? = nil
    ) -> ImportMercariPullSyncRequestScraped {
        return ImportMercariPullSyncRequestScraped(
            description: description ?? self.description,
            photoUrls: photoUrls ?? self.photoUrls,
            price: price ?? self.price,
            status: status ?? self.status,
            title: title ?? self.title
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - ImportMercariPullSyncResponse
struct ImportMercariPullSyncResponse: Codable, Equatable, Sendable {
    let ok: Bool
    let updated: [String]

    enum CodingKeys: String, CodingKey {
        case ok = "ok"
        case updated = "updated"
    }
}

// MARK: ImportMercariPullSyncResponse convenience initializers and mutators

extension ImportMercariPullSyncResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(ImportMercariPullSyncResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        ok: Bool? = nil,
        updated: [String]? = nil
    ) -> ImportMercariPullSyncResponse {
        return ImportMercariPullSyncResponse(
            ok: ok ?? self.ok,
            updated: updated ?? self.updated
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - ListMercariSaleInboxResponse
struct ListMercariSaleInboxResponse: Codable, Equatable, Sendable {
    let discarded: [ListMercariSaleInboxResponseDiscarded]
    let pending: [ListMercariSaleInboxResponsePending]

    enum CodingKeys: String, CodingKey {
        case discarded = "discarded"
        case pending = "pending"
    }
}

// MARK: ListMercariSaleInboxResponse convenience initializers and mutators

extension ListMercariSaleInboxResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(ListMercariSaleInboxResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        discarded: [ListMercariSaleInboxResponseDiscarded]? = nil,
        pending: [ListMercariSaleInboxResponsePending]? = nil
    ) -> ListMercariSaleInboxResponse {
        return ListMercariSaleInboxResponse(
            discarded: discarded ?? self.discarded,
            pending: pending ?? self.pending
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - ListMercariSaleInboxResponseDiscarded
struct ListMercariSaleInboxResponseDiscarded: Codable, Equatable, Sendable {
    let inboxState: InboxState
    let item: PurpleItem
    let missing: [Missing]
    let productId: String?
    let productTitle: String?
    let suggestedProductId: String?
    let suggestedProductTitle: String?
    let variantSku: String?

    enum CodingKeys: String, CodingKey {
        case inboxState = "inboxState"
        case item = "item"
        case missing = "missing"
        case productId = "productId"
        case productTitle = "productTitle"
        case suggestedProductId = "suggestedProductId"
        case suggestedProductTitle = "suggestedProductTitle"
        case variantSku = "variantSku"
    }
}

// MARK: ListMercariSaleInboxResponseDiscarded convenience initializers and mutators

extension ListMercariSaleInboxResponseDiscarded {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(ListMercariSaleInboxResponseDiscarded.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        inboxState: InboxState? = nil,
        item: PurpleItem? = nil,
        missing: [Missing]? = nil,
        productId: String?? = nil,
        productTitle: String?? = nil,
        suggestedProductId: String?? = nil,
        suggestedProductTitle: String?? = nil,
        variantSku: String?? = nil
    ) -> ListMercariSaleInboxResponseDiscarded {
        return ListMercariSaleInboxResponseDiscarded(
            inboxState: inboxState ?? self.inboxState,
            item: item ?? self.item,
            missing: missing ?? self.missing,
            productId: productId ?? self.productId,
            productTitle: productTitle ?? self.productTitle,
            suggestedProductId: suggestedProductId ?? self.suggestedProductId,
            suggestedProductTitle: suggestedProductTitle ?? self.suggestedProductTitle,
            variantSku: variantSku ?? self.variantSku
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

enum InboxState: String, Codable, Equatable, Sendable {
    case discarded = "discarded"
    case pending = "pending"
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - PurpleItem
struct PurpleItem: Codable, Equatable, Sendable {
    let buyerName: String?
    let mercariItemId: String
    let mercariOrderId: String?
    let priceSoldFor: Double?
    let quantity: Int?
    let shippingRevenue: Double?
    let soldAt: SoldAtUnion?
    let soldDate: String?
    let soldDateText: String?
    let status: ItemStatus?
    let takeHome: Double?
    let thumbnailUrl: String?
    let title: String?
    let trackingNumber: String?

    enum CodingKeys: String, CodingKey {
        case buyerName = "buyerName"
        case mercariItemId = "mercariItemId"
        case mercariOrderId = "mercariOrderId"
        case priceSoldFor = "priceSoldFor"
        case quantity = "quantity"
        case shippingRevenue = "shippingRevenue"
        case soldAt = "soldAt"
        case soldDate = "soldDate"
        case soldDateText = "soldDateText"
        case status = "status"
        case takeHome = "takeHome"
        case thumbnailUrl = "thumbnailUrl"
        case title = "title"
        case trackingNumber = "trackingNumber"
    }
}

// MARK: PurpleItem convenience initializers and mutators

extension PurpleItem {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(PurpleItem.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        buyerName: String?? = nil,
        mercariItemId: String? = nil,
        mercariOrderId: String?? = nil,
        priceSoldFor: Double?? = nil,
        quantity: Int?? = nil,
        shippingRevenue: Double?? = nil,
        soldAt: SoldAtUnion?? = nil,
        soldDate: String?? = nil,
        soldDateText: String?? = nil,
        status: ItemStatus?? = nil,
        takeHome: Double?? = nil,
        thumbnailUrl: String?? = nil,
        title: String?? = nil,
        trackingNumber: String?? = nil
    ) -> PurpleItem {
        return PurpleItem(
            buyerName: buyerName ?? self.buyerName,
            mercariItemId: mercariItemId ?? self.mercariItemId,
            mercariOrderId: mercariOrderId ?? self.mercariOrderId,
            priceSoldFor: priceSoldFor ?? self.priceSoldFor,
            quantity: quantity ?? self.quantity,
            shippingRevenue: shippingRevenue ?? self.shippingRevenue,
            soldAt: soldAt ?? self.soldAt,
            soldDate: soldDate ?? self.soldDate,
            soldDateText: soldDateText ?? self.soldDateText,
            status: status ?? self.status,
            takeHome: takeHome ?? self.takeHome,
            thumbnailUrl: thumbnailUrl ?? self.thumbnailUrl,
            title: title ?? self.title,
            trackingNumber: trackingNumber ?? self.trackingNumber
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

enum SoldAtUnion: Codable, Equatable, Sendable {
    case dateTime(Date)
    case integer(Int)
    case null

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let x = try? container.decode(Int.self) {
            self = .integer(x)
            return
        }
        if let x = try? container.decode(Date.self) {
            self = .dateTime(x)
            return
        }
        if container.decodeNil() {
            self = .null
            return
        }
        throw DecodingError.typeMismatch(SoldAtUnion.self, DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Wrong type for SoldAtUnion"))
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .dateTime(let x):
            try container.encode(x)
        case .integer(let x):
            try container.encode(x)
        case .null:
            try container.encodeNil()
        }
    }
}

enum ItemStatus: String, Codable, Equatable, Sendable {
    case cancelled = "cancelled"
    case complete = "complete"
    case delivered = "delivered"
    case pending = "pending"
    case returned = "returned"
    case shipped = "shipped"
}

enum Missing: String, Codable, Equatable, Sendable {
    case date = "date"
    case price = "price"
    case title = "title"
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - ListMercariSaleInboxResponsePending
struct ListMercariSaleInboxResponsePending: Codable, Equatable, Sendable {
    let inboxState: InboxState
    let item: FluffyItem
    let missing: [Missing]
    let productId: String?
    let productTitle: String?
    let suggestedProductId: String?
    let suggestedProductTitle: String?
    let variantSku: String?

    enum CodingKeys: String, CodingKey {
        case inboxState = "inboxState"
        case item = "item"
        case missing = "missing"
        case productId = "productId"
        case productTitle = "productTitle"
        case suggestedProductId = "suggestedProductId"
        case suggestedProductTitle = "suggestedProductTitle"
        case variantSku = "variantSku"
    }
}

// MARK: ListMercariSaleInboxResponsePending convenience initializers and mutators

extension ListMercariSaleInboxResponsePending {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(ListMercariSaleInboxResponsePending.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        inboxState: InboxState? = nil,
        item: FluffyItem? = nil,
        missing: [Missing]? = nil,
        productId: String?? = nil,
        productTitle: String?? = nil,
        suggestedProductId: String?? = nil,
        suggestedProductTitle: String?? = nil,
        variantSku: String?? = nil
    ) -> ListMercariSaleInboxResponsePending {
        return ListMercariSaleInboxResponsePending(
            inboxState: inboxState ?? self.inboxState,
            item: item ?? self.item,
            missing: missing ?? self.missing,
            productId: productId ?? self.productId,
            productTitle: productTitle ?? self.productTitle,
            suggestedProductId: suggestedProductId ?? self.suggestedProductId,
            suggestedProductTitle: suggestedProductTitle ?? self.suggestedProductTitle,
            variantSku: variantSku ?? self.variantSku
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - FluffyItem
struct FluffyItem: Codable, Equatable, Sendable {
    let buyerName: String?
    let mercariItemId: String
    let mercariOrderId: String?
    let priceSoldFor: Double?
    let quantity: Int?
    let shippingRevenue: Double?
    let soldAt: SoldAtUnion?
    let soldDate: String?
    let soldDateText: String?
    let status: ItemStatus?
    let takeHome: Double?
    let thumbnailUrl: String?
    let title: String?
    let trackingNumber: String?

    enum CodingKeys: String, CodingKey {
        case buyerName = "buyerName"
        case mercariItemId = "mercariItemId"
        case mercariOrderId = "mercariOrderId"
        case priceSoldFor = "priceSoldFor"
        case quantity = "quantity"
        case shippingRevenue = "shippingRevenue"
        case soldAt = "soldAt"
        case soldDate = "soldDate"
        case soldDateText = "soldDateText"
        case status = "status"
        case takeHome = "takeHome"
        case thumbnailUrl = "thumbnailUrl"
        case title = "title"
        case trackingNumber = "trackingNumber"
    }
}

// MARK: FluffyItem convenience initializers and mutators

extension FluffyItem {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(FluffyItem.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        buyerName: String?? = nil,
        mercariItemId: String? = nil,
        mercariOrderId: String?? = nil,
        priceSoldFor: Double?? = nil,
        quantity: Int?? = nil,
        shippingRevenue: Double?? = nil,
        soldAt: SoldAtUnion?? = nil,
        soldDate: String?? = nil,
        soldDateText: String?? = nil,
        status: ItemStatus?? = nil,
        takeHome: Double?? = nil,
        thumbnailUrl: String?? = nil,
        title: String?? = nil,
        trackingNumber: String?? = nil
    ) -> FluffyItem {
        return FluffyItem(
            buyerName: buyerName ?? self.buyerName,
            mercariItemId: mercariItemId ?? self.mercariItemId,
            mercariOrderId: mercariOrderId ?? self.mercariOrderId,
            priceSoldFor: priceSoldFor ?? self.priceSoldFor,
            quantity: quantity ?? self.quantity,
            shippingRevenue: shippingRevenue ?? self.shippingRevenue,
            soldAt: soldAt ?? self.soldAt,
            soldDate: soldDate ?? self.soldDate,
            soldDateText: soldDateText ?? self.soldDateText,
            status: status ?? self.status,
            takeHome: takeHome ?? self.takeHome,
            thumbnailUrl: thumbnailUrl ?? self.thumbnailUrl,
            title: title ?? self.title,
            trackingNumber: trackingNumber ?? self.trackingNumber
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - ListWeverseOrderTasksRequest
struct ListWeverseOrderTasksRequest: Codable, Equatable, Sendable {
    let cursor: String?
    let limit: Int?
    let status: ListWeverseOrderTasksRequestStatus?

    enum CodingKeys: String, CodingKey {
        case cursor = "cursor"
        case limit = "limit"
        case status = "status"
    }
}

// MARK: ListWeverseOrderTasksRequest convenience initializers and mutators

extension ListWeverseOrderTasksRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(ListWeverseOrderTasksRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        cursor: String?? = nil,
        limit: Int?? = nil,
        status: ListWeverseOrderTasksRequestStatus?? = nil
    ) -> ListWeverseOrderTasksRequest {
        return ListWeverseOrderTasksRequest(
            cursor: cursor ?? self.cursor,
            limit: limit ?? self.limit,
            status: status ?? self.status
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

enum ListWeverseOrderTasksRequestStatus: String, Codable, Equatable, Sendable {
    case cancelled = "cancelled"
    case ordered = "ordered"
    case pending = "pending"
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - ListWeverseOrderTasksResponse
struct ListWeverseOrderTasksResponse: Codable, Equatable, Sendable {
    let nextCursor: String?
    let tasks: [WeverseOrderTaskWithId]

    enum CodingKeys: String, CodingKey {
        case nextCursor = "nextCursor"
        case tasks = "tasks"
    }
}

// MARK: ListWeverseOrderTasksResponse convenience initializers and mutators

extension ListWeverseOrderTasksResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(ListWeverseOrderTasksResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        nextCursor: String?? = nil,
        tasks: [WeverseOrderTaskWithId]? = nil
    ) -> ListWeverseOrderTasksResponse {
        return ListWeverseOrderTasksResponse(
            nextCursor: nextCursor ?? self.nextCursor,
            tasks: tasks ?? self.tasks
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - WeverseOrderTaskWithId
struct WeverseOrderTaskWithId: Codable, Equatable, Sendable {
    let costPaid: Double?
    let createdAt: WeverseOrderTaskWithIdCreatedAt
    let id: String
    let listingTitle: String?
    let orderedAt: OrderedAt?
    let orderNumber: String?
    let productId: String
    let saleId: String
    let status: ListWeverseOrderTasksRequestStatus
    let thumbnailUrl: String?
    let userId: String
    let variantId: String?
    let weverseSaleId: String?
    let weverseUrl: String?

    enum CodingKeys: String, CodingKey {
        case costPaid = "costPaid"
        case createdAt = "createdAt"
        case id = "id"
        case listingTitle = "listingTitle"
        case orderedAt = "orderedAt"
        case orderNumber = "orderNumber"
        case productId = "productId"
        case saleId = "saleId"
        case status = "status"
        case thumbnailUrl = "thumbnailUrl"
        case userId = "userId"
        case variantId = "variantId"
        case weverseSaleId = "weverseSaleId"
        case weverseUrl = "weverseUrl"
    }
}

// MARK: WeverseOrderTaskWithId convenience initializers and mutators

extension WeverseOrderTaskWithId {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(WeverseOrderTaskWithId.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        costPaid: Double?? = nil,
        createdAt: WeverseOrderTaskWithIdCreatedAt? = nil,
        id: String? = nil,
        listingTitle: String?? = nil,
        orderedAt: OrderedAt?? = nil,
        orderNumber: String?? = nil,
        productId: String? = nil,
        saleId: String? = nil,
        status: ListWeverseOrderTasksRequestStatus? = nil,
        thumbnailUrl: String?? = nil,
        userId: String? = nil,
        variantId: String?? = nil,
        weverseSaleId: String?? = nil,
        weverseUrl: String?? = nil
    ) -> WeverseOrderTaskWithId {
        return WeverseOrderTaskWithId(
            costPaid: costPaid ?? self.costPaid,
            createdAt: createdAt ?? self.createdAt,
            id: id ?? self.id,
            listingTitle: listingTitle ?? self.listingTitle,
            orderedAt: orderedAt ?? self.orderedAt,
            orderNumber: orderNumber ?? self.orderNumber,
            productId: productId ?? self.productId,
            saleId: saleId ?? self.saleId,
            status: status ?? self.status,
            thumbnailUrl: thumbnailUrl ?? self.thumbnailUrl,
            userId: userId ?? self.userId,
            variantId: variantId ?? self.variantId,
            weverseSaleId: weverseSaleId ?? self.weverseSaleId,
            weverseUrl: weverseUrl ?? self.weverseUrl
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - WeverseOrderTaskWithIdCreatedAt
struct WeverseOrderTaskWithIdCreatedAt: Codable, Equatable, Sendable {
    let nanoseconds: Int
    let seconds: Int

    enum CodingKeys: String, CodingKey {
        case nanoseconds = "_nanoseconds"
        case seconds = "_seconds"
    }
}

// MARK: WeverseOrderTaskWithIdCreatedAt convenience initializers and mutators

extension WeverseOrderTaskWithIdCreatedAt {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(WeverseOrderTaskWithIdCreatedAt.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        nanoseconds: Int? = nil,
        seconds: Int? = nil
    ) -> WeverseOrderTaskWithIdCreatedAt {
        return WeverseOrderTaskWithIdCreatedAt(
            nanoseconds: nanoseconds ?? self.nanoseconds,
            seconds: seconds ?? self.seconds
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - OrderedAt
struct OrderedAt: Codable, Equatable, Sendable {
    let nanoseconds: Int
    let seconds: Int

    enum CodingKeys: String, CodingKey {
        case nanoseconds = "_nanoseconds"
        case seconds = "_seconds"
    }
}

// MARK: OrderedAt convenience initializers and mutators

extension OrderedAt {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(OrderedAt.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        nanoseconds: Int? = nil,
        seconds: Int? = nil
    ) -> OrderedAt {
        return OrderedAt(
            nanoseconds: nanoseconds ?? self.nanoseconds,
            seconds: seconds ?? self.seconds
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - ListingFields
struct ListingFields: Codable, Equatable, Sendable {
    let brand: String?
    let category: String?
    let condition: Condition?
    let confidence: Double?
    let description: String?
    let grade: String?
    let gradeCertNumber: String?
    let grader: String?
    let heightIn: Double?
    let itemSpecifics: [String: String]?
    let lengthIn: Double?
    let shortTitle: String?
    let suggestedPrice: Double?
    let tags: [String]?
    let title: String?
    let weightOz: Double?
    let widthIn: Double?

    enum CodingKeys: String, CodingKey {
        case brand = "brand"
        case category = "category"
        case condition = "condition"
        case confidence = "confidence"
        case description = "description"
        case grade = "grade"
        case gradeCertNumber = "gradeCertNumber"
        case grader = "grader"
        case heightIn = "heightIn"
        case itemSpecifics = "itemSpecifics"
        case lengthIn = "lengthIn"
        case shortTitle = "shortTitle"
        case suggestedPrice = "suggestedPrice"
        case tags = "tags"
        case title = "title"
        case weightOz = "weightOz"
        case widthIn = "widthIn"
    }
}

// MARK: ListingFields convenience initializers and mutators

extension ListingFields {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(ListingFields.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        brand: String?? = nil,
        category: String?? = nil,
        condition: Condition?? = nil,
        confidence: Double?? = nil,
        description: String?? = nil,
        grade: String?? = nil,
        gradeCertNumber: String?? = nil,
        grader: String?? = nil,
        heightIn: Double?? = nil,
        itemSpecifics: [String: String]?? = nil,
        lengthIn: Double?? = nil,
        shortTitle: String?? = nil,
        suggestedPrice: Double?? = nil,
        tags: [String]?? = nil,
        title: String?? = nil,
        weightOz: Double?? = nil,
        widthIn: Double?? = nil
    ) -> ListingFields {
        return ListingFields(
            brand: brand ?? self.brand,
            category: category ?? self.category,
            condition: condition ?? self.condition,
            confidence: confidence ?? self.confidence,
            description: description ?? self.description,
            grade: grade ?? self.grade,
            gradeCertNumber: gradeCertNumber ?? self.gradeCertNumber,
            grader: grader ?? self.grader,
            heightIn: heightIn ?? self.heightIn,
            itemSpecifics: itemSpecifics ?? self.itemSpecifics,
            lengthIn: lengthIn ?? self.lengthIn,
            shortTitle: shortTitle ?? self.shortTitle,
            suggestedPrice: suggestedPrice ?? self.suggestedPrice,
            tags: tags ?? self.tags,
            title: title ?? self.title,
            weightOz: weightOz ?? self.weightOz,
            widthIn: widthIn ?? self.widthIn
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - MarkPurchaseOrderReceivedRequest
struct MarkPurchaseOrderReceivedRequest: Codable, Equatable, Sendable {
    let purchaseOrderId: String
    let quantity: Int?

    enum CodingKeys: String, CodingKey {
        case purchaseOrderId = "purchaseOrderId"
        case quantity = "quantity"
    }
}

// MARK: MarkPurchaseOrderReceivedRequest convenience initializers and mutators

extension MarkPurchaseOrderReceivedRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(MarkPurchaseOrderReceivedRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        purchaseOrderId: String? = nil,
        quantity: Int?? = nil
    ) -> MarkPurchaseOrderReceivedRequest {
        return MarkPurchaseOrderReceivedRequest(
            purchaseOrderId: purchaseOrderId ?? self.purchaseOrderId,
            quantity: quantity ?? self.quantity
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - MarkPurchaseOrderReceivedResponse
struct MarkPurchaseOrderReceivedResponse: Codable, Equatable, Sendable {
    let added: Int
    let newQuantity: Double?
    let success: Bool

    enum CodingKeys: String, CodingKey {
        case added = "added"
        case newQuantity = "newQuantity"
        case success = "success"
    }
}

// MARK: MarkPurchaseOrderReceivedResponse convenience initializers and mutators

extension MarkPurchaseOrderReceivedResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(MarkPurchaseOrderReceivedResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        added: Int? = nil,
        newQuantity: Double?? = nil,
        success: Bool? = nil
    ) -> MarkPurchaseOrderReceivedResponse {
        return MarkPurchaseOrderReceivedResponse(
            added: added ?? self.added,
            newQuantity: newQuantity ?? self.newQuantity,
            success: success ?? self.success
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - MarkSoldOutAndCascadeRequest
struct MarkSoldOutAndCascadeRequest: Codable, Equatable, Sendable {
    let productId: String
    let skipPlatforms: [SkipPlatform]?

    enum CodingKeys: String, CodingKey {
        case productId = "productId"
        case skipPlatforms = "skipPlatforms"
    }
}

// MARK: MarkSoldOutAndCascadeRequest convenience initializers and mutators

extension MarkSoldOutAndCascadeRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(MarkSoldOutAndCascadeRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        productId: String? = nil,
        skipPlatforms: [SkipPlatform]?? = nil
    ) -> MarkSoldOutAndCascadeRequest {
        return MarkSoldOutAndCascadeRequest(
            productId: productId ?? self.productId,
            skipPlatforms: skipPlatforms ?? self.skipPlatforms
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

enum SkipPlatform: String, Codable, Equatable, Sendable {
    case ebay = "ebay"
    case etsy = "etsy"
    case mercari = "mercari"
    case tiktok = "tiktok"
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - MarkSoldOutAndCascadeResponse
struct MarkSoldOutAndCascadeResponse: Codable, Equatable, Sendable {
    let errors: [String: String]?
    let platforms: [String: String]?
    let previousQuantity: Int?
    let success: Bool

    enum CodingKeys: String, CodingKey {
        case errors = "errors"
        case platforms = "platforms"
        case previousQuantity = "previousQuantity"
        case success = "success"
    }
}

// MARK: MarkSoldOutAndCascadeResponse convenience initializers and mutators

extension MarkSoldOutAndCascadeResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(MarkSoldOutAndCascadeResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        errors: [String: String]?? = nil,
        platforms: [String: String]?? = nil,
        previousQuantity: Int?? = nil,
        success: Bool? = nil
    ) -> MarkSoldOutAndCascadeResponse {
        return MarkSoldOutAndCascadeResponse(
            errors: errors ?? self.errors,
            platforms: platforms ?? self.platforms,
            previousQuantity: previousQuantity ?? self.previousQuantity,
            success: success ?? self.success
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - MercariBatchResult
struct MercariBatchResult: Codable, Equatable, Sendable {
    let mercariItemId: String
    let outcome: MercariBatchResultOutcome
    let pointerWritten: Bool?
    let productId: String?
    let saleId: String?
    let warning: String?

    enum CodingKeys: String, CodingKey {
        case mercariItemId = "mercariItemId"
        case outcome = "outcome"
        case pointerWritten = "pointerWritten"
        case productId = "productId"
        case saleId = "saleId"
        case warning = "warning"
    }
}

// MARK: MercariBatchResult convenience initializers and mutators

extension MercariBatchResult {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(MercariBatchResult.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        mercariItemId: String? = nil,
        outcome: MercariBatchResultOutcome? = nil,
        pointerWritten: Bool?? = nil,
        productId: String?? = nil,
        saleId: String?? = nil,
        warning: String?? = nil
    ) -> MercariBatchResult {
        return MercariBatchResult(
            mercariItemId: mercariItemId ?? self.mercariItemId,
            outcome: outcome ?? self.outcome,
            pointerWritten: pointerWritten ?? self.pointerWritten,
            productId: productId ?? self.productId,
            saleId: saleId ?? self.saleId,
            warning: warning ?? self.warning
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

enum MercariBatchResultOutcome: String, Codable, Equatable, Sendable {
    case duplicate = "duplicate"
    case noMatch = "no-match"
    case parseFailed = "parse-failed"
    case recorded = "recorded"
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - MercariBatchRow
struct MercariBatchRow: Codable, Equatable, Sendable {
    let mercariItemId: String

    enum CodingKeys: String, CodingKey {
        case mercariItemId = "mercariItemId"
    }
}

// MARK: MercariBatchRow convenience initializers and mutators

extension MercariBatchRow {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(MercariBatchRow.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        mercariItemId: String? = nil
    ) -> MercariBatchRow {
        return MercariBatchRow(
            mercariItemId: mercariItemId ?? self.mercariItemId
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - MercariListingStateRequest
struct MercariListingStateRequest: Codable, Equatable, Sendable {
    let action: MercariListingStateRequestAction
    let flags: [Flag]?
    let includeSizes: Bool?
    let mercariId: String?
    let productId: String
    let smartPricingLeftOn: Bool?
    let variantId: String?

    enum CodingKeys: String, CodingKey {
        case action = "action"
        case flags = "flags"
        case includeSizes = "includeSizes"
        case mercariId = "mercariId"
        case productId = "productId"
        case smartPricingLeftOn = "smartPricingLeftOn"
        case variantId = "variantId"
    }
}

// MARK: MercariListingStateRequest convenience initializers and mutators

extension MercariListingStateRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(MercariListingStateRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        action: MercariListingStateRequestAction? = nil,
        flags: [Flag]?? = nil,
        includeSizes: Bool?? = nil,
        mercariId: String?? = nil,
        productId: String? = nil,
        smartPricingLeftOn: Bool?? = nil,
        variantId: String?? = nil
    ) -> MercariListingStateRequest {
        return MercariListingStateRequest(
            action: action ?? self.action,
            flags: flags ?? self.flags,
            includeSizes: includeSizes ?? self.includeSizes,
            mercariId: mercariId ?? self.mercariId,
            productId: productId ?? self.productId,
            smartPricingLeftOn: smartPricingLeftOn ?? self.smartPricingLeftOn,
            variantId: variantId ?? self.variantId
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

enum MercariListingStateRequestAction: String, Codable, Equatable, Sendable {
    case handled = "handled"
    case pending = "pending"
    case pendingTimedOut = "pendingTimedOut"
    case posted = "posted"
    case remind = "remind"
    case smartPricing = "smartPricing"
    case unlink = "unlink"
}

enum Flag: String, Codable, Equatable, Sendable {
    case deactivation = "deactivation"
    case relist = "relist"
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - MercariListingStateResponse
struct MercariListingStateResponse: Codable, Equatable, Sendable {
    let productId: String
    let status: String?

    enum CodingKeys: String, CodingKey {
        case productId = "productId"
        case status = "status"
    }
}

// MARK: MercariListingStateResponse convenience initializers and mutators

extension MercariListingStateResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(MercariListingStateResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        productId: String? = nil,
        status: String?? = nil
    ) -> MercariListingStateResponse {
        return MercariListingStateResponse(
            productId: productId ?? self.productId,
            status: status ?? self.status
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - MercariReviewRow
struct MercariReviewRow: Codable, Equatable, Sendable {
    let mercariItemId: String
    let missing: [Missing]?
    let productId: String?
    let productTitle: String?
    let reviewState: ReviewState
    let saleId: String?
    let saleUpdated: Bool?
    let variantSku: String?
    let warning: String?

    enum CodingKeys: String, CodingKey {
        case mercariItemId = "mercariItemId"
        case missing = "missing"
        case productId = "productId"
        case productTitle = "productTitle"
        case reviewState = "reviewState"
        case saleId = "saleId"
        case saleUpdated = "saleUpdated"
        case variantSku = "variantSku"
        case warning = "warning"
    }
}

// MARK: MercariReviewRow convenience initializers and mutators

extension MercariReviewRow {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(MercariReviewRow.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        mercariItemId: String? = nil,
        missing: [Missing]?? = nil,
        productId: String?? = nil,
        productTitle: String?? = nil,
        reviewState: ReviewState? = nil,
        saleId: String?? = nil,
        saleUpdated: Bool?? = nil,
        variantSku: String?? = nil,
        warning: String?? = nil
    ) -> MercariReviewRow {
        return MercariReviewRow(
            mercariItemId: mercariItemId ?? self.mercariItemId,
            missing: missing ?? self.missing,
            productId: productId ?? self.productId,
            productTitle: productTitle ?? self.productTitle,
            reviewState: reviewState ?? self.reviewState,
            saleId: saleId ?? self.saleId,
            saleUpdated: saleUpdated ?? self.saleUpdated,
            variantSku: variantSku ?? self.variantSku,
            warning: warning ?? self.warning
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

enum ReviewState: String, Codable, Equatable, Sendable {
    case autoRecorded = "autoRecorded"
    case discarded = "discarded"
    case invalid = "invalid"
    case new = "new"
    case recorded = "recorded"
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - MercariScrapeItem
struct MercariScrapeItem: Codable, Equatable, Sendable {
    let buyerName: String?
    let mercariItemId: String
    let mercariOrderId: String?
    let priceSoldFor: Double
    let quantity: Int?
    let shippingRevenue: Double?
    let soldAt: SoldAtUnion?
    let soldDate: String?
    let soldDateText: String?
    let status: ItemStatus?
    let takeHome: Double?
    let thumbnailUrl: String?
    let title: String?
    let trackingNumber: String?

    enum CodingKeys: String, CodingKey {
        case buyerName = "buyerName"
        case mercariItemId = "mercariItemId"
        case mercariOrderId = "mercariOrderId"
        case priceSoldFor = "priceSoldFor"
        case quantity = "quantity"
        case shippingRevenue = "shippingRevenue"
        case soldAt = "soldAt"
        case soldDate = "soldDate"
        case soldDateText = "soldDateText"
        case status = "status"
        case takeHome = "takeHome"
        case thumbnailUrl = "thumbnailUrl"
        case title = "title"
        case trackingNumber = "trackingNumber"
    }
}

// MARK: MercariScrapeItem convenience initializers and mutators

extension MercariScrapeItem {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(MercariScrapeItem.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        buyerName: String?? = nil,
        mercariItemId: String? = nil,
        mercariOrderId: String?? = nil,
        priceSoldFor: Double? = nil,
        quantity: Int?? = nil,
        shippingRevenue: Double?? = nil,
        soldAt: SoldAtUnion?? = nil,
        soldDate: String?? = nil,
        soldDateText: String?? = nil,
        status: ItemStatus?? = nil,
        takeHome: Double?? = nil,
        thumbnailUrl: String?? = nil,
        title: String?? = nil,
        trackingNumber: String?? = nil
    ) -> MercariScrapeItem {
        return MercariScrapeItem(
            buyerName: buyerName ?? self.buyerName,
            mercariItemId: mercariItemId ?? self.mercariItemId,
            mercariOrderId: mercariOrderId ?? self.mercariOrderId,
            priceSoldFor: priceSoldFor ?? self.priceSoldFor,
            quantity: quantity ?? self.quantity,
            shippingRevenue: shippingRevenue ?? self.shippingRevenue,
            soldAt: soldAt ?? self.soldAt,
            soldDate: soldDate ?? self.soldDate,
            soldDateText: soldDateText ?? self.soldDateText,
            status: status ?? self.status,
            takeHome: takeHome ?? self.takeHome,
            thumbnailUrl: thumbnailUrl ?? self.thumbnailUrl,
            title: title ?? self.title,
            trackingNumber: trackingNumber ?? self.trackingNumber
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - Option
struct Option: Codable, Equatable, Sendable {
    let id: String?
    let name: String
    let values: [String]

    enum CodingKeys: String, CodingKey {
        case id = "id"
        case name = "name"
        case values = "values"
    }
}

// MARK: Option convenience initializers and mutators

extension Option {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(Option.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        id: String?? = nil,
        name: String? = nil,
        values: [String]? = nil
    ) -> Option {
        return Option(
            id: id ?? self.id,
            name: name ?? self.name,
            values: values ?? self.values
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - PhotoSwap
struct PhotoSwap: Codable, Equatable, Sendable {
    let from: String
    let to: String

    enum CodingKeys: String, CodingKey {
        case from = "from"
        case to = "to"
    }
}

// MARK: PhotoSwap convenience initializers and mutators

extension PhotoSwap {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(PhotoSwap.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        from: String? = nil,
        to: String? = nil
    ) -> PhotoSwap {
        return PhotoSwap(
            from: from ?? self.from,
            to: to ?? self.to
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - PlatformOutcome
struct PlatformOutcome: Codable, Equatable, Sendable {
    let message: String?
    let state: PlatformOutcomeState

    enum CodingKeys: String, CodingKey {
        case message = "message"
        case state = "state"
    }
}

// MARK: PlatformOutcome convenience initializers and mutators

extension PlatformOutcome {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(PlatformOutcome.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        message: String?? = nil,
        state: PlatformOutcomeState? = nil
    ) -> PlatformOutcome {
        return PlatformOutcome(
            message: message ?? self.message,
            state: state ?? self.state
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

enum PlatformOutcomeState: String, Codable, Equatable, Sendable {
    case failed = "failed"
    case needsClient = "needsClient"
    case skipped = "skipped"
    case updated = "updated"
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - PostToWonniRequest
struct PostToWonniRequest: Codable, Equatable, Sendable {
    let aiTracking: AITracking?
    let productId: String

    enum CodingKeys: String, CodingKey {
        case aiTracking = "aiTracking"
        case productId = "productId"
    }
}

// MARK: PostToWonniRequest convenience initializers and mutators

extension PostToWonniRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(PostToWonniRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        aiTracking: AITracking?? = nil,
        productId: String? = nil
    ) -> PostToWonniRequest {
        return PostToWonniRequest(
            aiTracking: aiTracking ?? self.aiTracking,
            productId: productId ?? self.productId
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - AITracking
struct AITracking: Codable, Equatable, Sendable {
    let undoCount: Int?
    let visionTitle: String?
    let visionTitleAccepted: Bool?

    enum CodingKeys: String, CodingKey {
        case undoCount = "undoCount"
        case visionTitle = "visionTitle"
        case visionTitleAccepted = "visionTitleAccepted"
    }
}

// MARK: AITracking convenience initializers and mutators

extension AITracking {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(AITracking.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        undoCount: Int?? = nil,
        visionTitle: String?? = nil,
        visionTitleAccepted: Bool?? = nil
    ) -> AITracking {
        return AITracking(
            undoCount: undoCount ?? self.undoCount,
            visionTitle: visionTitle ?? self.visionTitle,
            visionTitleAccepted: visionTitleAccepted ?? self.visionTitleAccepted
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - PostToWonniResponse
struct PostToWonniResponse: Codable, Equatable, Sendable {
    let alreadyPosted: Bool
    let listingId: String
    let skipped: Bool?

    enum CodingKeys: String, CodingKey {
        case alreadyPosted = "alreadyPosted"
        case listingId = "listingId"
        case skipped = "skipped"
    }
}

// MARK: PostToWonniResponse convenience initializers and mutators

extension PostToWonniResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(PostToWonniResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        alreadyPosted: Bool? = nil,
        listingId: String? = nil,
        skipped: Bool?? = nil
    ) -> PostToWonniResponse {
        return PostToWonniResponse(
            alreadyPosted: alreadyPosted ?? self.alreadyPosted,
            listingId: listingId ?? self.listingId,
            skipped: skipped ?? self.skipped
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - ProductDoc
struct ProductDoc: Codable, Equatable, Sendable {
    let hasVariants: Bool?
    let options: [OptionElement]?
    let priceVariesBySubVariation: Bool?
    let priceVariesByVariant: Bool?
    let quantityVariesBySubVariation: Bool?
    let quantityVariesByVariant: Bool?
    let variants: [Variant]?
    let variationPrices: [String: Double]?

    enum CodingKeys: String, CodingKey {
        case hasVariants = "hasVariants"
        case options = "options"
        case priceVariesBySubVariation = "priceVariesBySubVariation"
        case priceVariesByVariant = "priceVariesByVariant"
        case quantityVariesBySubVariation = "quantityVariesBySubVariation"
        case quantityVariesByVariant = "quantityVariesByVariant"
        case variants = "variants"
        case variationPrices = "variationPrices"
    }
}

// MARK: ProductDoc convenience initializers and mutators

extension ProductDoc {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(ProductDoc.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        hasVariants: Bool?? = nil,
        options: [OptionElement]?? = nil,
        priceVariesBySubVariation: Bool?? = nil,
        priceVariesByVariant: Bool?? = nil,
        quantityVariesBySubVariation: Bool?? = nil,
        quantityVariesByVariant: Bool?? = nil,
        variants: [Variant]?? = nil,
        variationPrices: [String: Double]?? = nil
    ) -> ProductDoc {
        return ProductDoc(
            hasVariants: hasVariants ?? self.hasVariants,
            options: options ?? self.options,
            priceVariesBySubVariation: priceVariesBySubVariation ?? self.priceVariesBySubVariation,
            priceVariesByVariant: priceVariesByVariant ?? self.priceVariesByVariant,
            quantityVariesBySubVariation: quantityVariesBySubVariation ?? self.quantityVariesBySubVariation,
            quantityVariesByVariant: quantityVariesByVariant ?? self.quantityVariesByVariant,
            variants: variants ?? self.variants,
            variationPrices: variationPrices ?? self.variationPrices
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - OptionElement
struct OptionElement: Codable, Equatable, Sendable {
    let id: String?
    let name: String
    let values: [String]

    enum CodingKeys: String, CodingKey {
        case id = "id"
        case name = "name"
        case values = "values"
    }
}

// MARK: OptionElement convenience initializers and mutators

extension OptionElement {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(OptionElement.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        id: String?? = nil,
        name: String? = nil,
        values: [String]? = nil
    ) -> OptionElement {
        return OptionElement(
            id: id ?? self.id,
            name: name ?? self.name,
            values: values ?? self.values
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - Variant
struct Variant: Codable, Equatable, Sendable {
    let active: Bool
    let crossPostListingIds: VariantCrossPostListingIds
    let crossPostStatus: VariantCrossPostStatus
    let id: String
    let mercariUrl: String?
    let optionValues: [String: String]
    let pendingMercariDeactivation: Bool?
    let pendingMercariRelist: Bool?
    let price: Double?
    let quantity: Int
    let sku: String?
    let sourcePrice: Double?
    let sourceVariantId: String?

    enum CodingKeys: String, CodingKey {
        case active = "active"
        case crossPostListingIds = "crossPostListingIds"
        case crossPostStatus = "crossPostStatus"
        case id = "id"
        case mercariUrl = "mercariUrl"
        case optionValues = "optionValues"
        case pendingMercariDeactivation = "pendingMercariDeactivation"
        case pendingMercariRelist = "pendingMercariRelist"
        case price = "price"
        case quantity = "quantity"
        case sku = "sku"
        case sourcePrice = "sourcePrice"
        case sourceVariantId = "sourceVariantId"
    }
}

// MARK: Variant convenience initializers and mutators

extension Variant {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(Variant.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        active: Bool? = nil,
        crossPostListingIds: VariantCrossPostListingIds? = nil,
        crossPostStatus: VariantCrossPostStatus? = nil,
        id: String? = nil,
        mercariUrl: String?? = nil,
        optionValues: [String: String]? = nil,
        pendingMercariDeactivation: Bool?? = nil,
        pendingMercariRelist: Bool?? = nil,
        price: Double?? = nil,
        quantity: Int? = nil,
        sku: String?? = nil,
        sourcePrice: Double?? = nil,
        sourceVariantId: String?? = nil
    ) -> Variant {
        return Variant(
            active: active ?? self.active,
            crossPostListingIds: crossPostListingIds ?? self.crossPostListingIds,
            crossPostStatus: crossPostStatus ?? self.crossPostStatus,
            id: id ?? self.id,
            mercariUrl: mercariUrl ?? self.mercariUrl,
            optionValues: optionValues ?? self.optionValues,
            pendingMercariDeactivation: pendingMercariDeactivation ?? self.pendingMercariDeactivation,
            pendingMercariRelist: pendingMercariRelist ?? self.pendingMercariRelist,
            price: price ?? self.price,
            quantity: quantity ?? self.quantity,
            sku: sku ?? self.sku,
            sourcePrice: sourcePrice ?? self.sourcePrice,
            sourceVariantId: sourceVariantId ?? self.sourceVariantId
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - VariantCrossPostListingIds
struct VariantCrossPostListingIds: Codable, Equatable, Sendable {
    let ebay: String?
    let etsy: String?
    let mercari: String?
    let tiktok: String?

    enum CodingKeys: String, CodingKey {
        case ebay = "ebay"
        case etsy = "etsy"
        case mercari = "mercari"
        case tiktok = "tiktok"
    }
}

// MARK: VariantCrossPostListingIds convenience initializers and mutators

extension VariantCrossPostListingIds {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(VariantCrossPostListingIds.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        ebay: String?? = nil,
        etsy: String?? = nil,
        mercari: String?? = nil,
        tiktok: String?? = nil
    ) -> VariantCrossPostListingIds {
        return VariantCrossPostListingIds(
            ebay: ebay ?? self.ebay,
            etsy: etsy ?? self.etsy,
            mercari: mercari ?? self.mercari,
            tiktok: tiktok ?? self.tiktok
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - VariantCrossPostStatus
struct VariantCrossPostStatus: Codable, Equatable, Sendable {
    let ebay: String?
    let etsy: String?
    let mercari: String?
    let tiktok: String?

    enum CodingKeys: String, CodingKey {
        case ebay = "ebay"
        case etsy = "etsy"
        case mercari = "mercari"
        case tiktok = "tiktok"
    }
}

// MARK: VariantCrossPostStatus convenience initializers and mutators

extension VariantCrossPostStatus {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(VariantCrossPostStatus.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        ebay: String?? = nil,
        etsy: String?? = nil,
        mercari: String?? = nil,
        tiktok: String?? = nil
    ) -> VariantCrossPostStatus {
        return VariantCrossPostStatus(
            ebay: ebay ?? self.ebay,
            etsy: etsy ?? self.etsy,
            mercari: mercari ?? self.mercari,
            tiktok: tiktok ?? self.tiktok
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - ProductUpdateRequest
struct ProductUpdateRequest: Codable, Sendable {
    let fields: ProductUpdateRequestFields
    let productId: String

    enum CodingKeys: String, CodingKey {
        case fields = "fields"
        case productId = "productId"
    }
}

// MARK: ProductUpdateRequest convenience initializers and mutators

extension ProductUpdateRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(ProductUpdateRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        fields: ProductUpdateRequestFields? = nil,
        productId: String? = nil
    ) -> ProductUpdateRequest {
        return ProductUpdateRequest(
            fields: fields ?? self.fields,
            productId: productId ?? self.productId
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - ProductUpdateRequestFields
struct ProductUpdateRequestFields: Codable, Sendable {
    let brand: String?
    let condition: String?
    let description: String?
    let heightIn: Double?
    let imageAssets: [[String: JSONAny]]?
    let images: [String]?
    let lengthIn: Double?
    let listingImages: [String]?
    let listingPrice: Double?
    let options: [[String: JSONAny]]?
    let quantity: Int?
    let sourcePrice: Double?
    let tags: [String]?
    let title: String?
    let variants: [[String: JSONAny]]?
    let weightLbs: Double?
    let weightOz: Double?
    let widthIn: Double?

    enum CodingKeys: String, CodingKey {
        case brand = "brand"
        case condition = "condition"
        case description = "description"
        case heightIn = "heightIn"
        case imageAssets = "imageAssets"
        case images = "images"
        case lengthIn = "lengthIn"
        case listingImages = "listingImages"
        case listingPrice = "listingPrice"
        case options = "options"
        case quantity = "quantity"
        case sourcePrice = "sourcePrice"
        case tags = "tags"
        case title = "title"
        case variants = "variants"
        case weightLbs = "weightLbs"
        case weightOz = "weightOz"
        case widthIn = "widthIn"
    }
}

// MARK: ProductUpdateRequestFields convenience initializers and mutators

extension ProductUpdateRequestFields {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(ProductUpdateRequestFields.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        brand: String?? = nil,
        condition: String?? = nil,
        description: String?? = nil,
        heightIn: Double?? = nil,
        imageAssets: [[String: JSONAny]]?? = nil,
        images: [String]?? = nil,
        lengthIn: Double?? = nil,
        listingImages: [String]?? = nil,
        listingPrice: Double?? = nil,
        options: [[String: JSONAny]]?? = nil,
        quantity: Int?? = nil,
        sourcePrice: Double?? = nil,
        tags: [String]?? = nil,
        title: String?? = nil,
        variants: [[String: JSONAny]]?? = nil,
        weightLbs: Double?? = nil,
        weightOz: Double?? = nil,
        widthIn: Double?? = nil
    ) -> ProductUpdateRequestFields {
        return ProductUpdateRequestFields(
            brand: brand ?? self.brand,
            condition: condition ?? self.condition,
            description: description ?? self.description,
            heightIn: heightIn ?? self.heightIn,
            imageAssets: imageAssets ?? self.imageAssets,
            images: images ?? self.images,
            lengthIn: lengthIn ?? self.lengthIn,
            listingImages: listingImages ?? self.listingImages,
            listingPrice: listingPrice ?? self.listingPrice,
            options: options ?? self.options,
            quantity: quantity ?? self.quantity,
            sourcePrice: sourcePrice ?? self.sourcePrice,
            tags: tags ?? self.tags,
            title: title ?? self.title,
            variants: variants ?? self.variants,
            weightLbs: weightLbs ?? self.weightLbs,
            weightOz: weightOz ?? self.weightOz,
            widthIn: widthIn ?? self.widthIn
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - ProductUpdateResponse
struct ProductUpdateResponse: Codable, Equatable, Sendable {
    let changed: [String]
    let platforms: [String: PlatformOutcome]
    let productId: String
    let warnings: [String]

    enum CodingKeys: String, CodingKey {
        case changed = "changed"
        case platforms = "platforms"
        case productId = "productId"
        case warnings = "warnings"
    }
}

// MARK: ProductUpdateResponse convenience initializers and mutators

extension ProductUpdateResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(ProductUpdateResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        changed: [String]? = nil,
        platforms: [String: PlatformOutcome]? = nil,
        productId: String? = nil,
        warnings: [String]? = nil
    ) -> ProductUpdateResponse {
        return ProductUpdateResponse(
            changed: changed ?? self.changed,
            platforms: platforms ?? self.platforms,
            productId: productId ?? self.productId,
            warnings: warnings ?? self.warnings
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - PushEbayQuantityUpdateRequest
struct PushEbayQuantityUpdateRequest: Codable, Equatable, Sendable {
    let productId: String
    let variantSku: String?

    enum CodingKeys: String, CodingKey {
        case productId = "productId"
        case variantSku = "variantSku"
    }
}

// MARK: PushEbayQuantityUpdateRequest convenience initializers and mutators

extension PushEbayQuantityUpdateRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(PushEbayQuantityUpdateRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        productId: String? = nil,
        variantSku: String?? = nil
    ) -> PushEbayQuantityUpdateRequest {
        return PushEbayQuantityUpdateRequest(
            productId: productId ?? self.productId,
            variantSku: variantSku ?? self.variantSku
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - PushEbayQuantityUpdateResponse
struct PushEbayQuantityUpdateResponse: Codable, Equatable, Sendable {
    let outcome: PushEbayQuantityUpdateResponseOutcome

    enum CodingKeys: String, CodingKey {
        case outcome = "outcome"
    }
}

// MARK: PushEbayQuantityUpdateResponse convenience initializers and mutators

extension PushEbayQuantityUpdateResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(PushEbayQuantityUpdateResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        outcome: PushEbayQuantityUpdateResponseOutcome? = nil
    ) -> PushEbayQuantityUpdateResponse {
        return PushEbayQuantityUpdateResponse(
            outcome: outcome ?? self.outcome
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

enum PushEbayQuantityUpdateResponseOutcome: String, Codable, Equatable, Sendable {
    case failed = "failed"
    case skipped = "skipped"
    case updated = "updated"
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - PushProductEditsRequest
struct PushProductEditsRequest: Codable, Equatable, Sendable {
    let productId: String

    enum CodingKeys: String, CodingKey {
        case productId = "productId"
    }
}

// MARK: PushProductEditsRequest convenience initializers and mutators

extension PushProductEditsRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(PushProductEditsRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        productId: String? = nil
    ) -> PushProductEditsRequest {
        return PushProductEditsRequest(
            productId: productId ?? self.productId
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - PushProductEditsResponse
struct PushProductEditsResponse: Codable, Equatable, Sendable {
    let failed: [PushProductEditsResponseFailed]
    let manualUpdate: [String]
    let updated: [String]

    enum CodingKeys: String, CodingKey {
        case failed = "failed"
        case manualUpdate = "manualUpdate"
        case updated = "updated"
    }
}

// MARK: PushProductEditsResponse convenience initializers and mutators

extension PushProductEditsResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(PushProductEditsResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        failed: [PushProductEditsResponseFailed]? = nil,
        manualUpdate: [String]? = nil,
        updated: [String]? = nil
    ) -> PushProductEditsResponse {
        return PushProductEditsResponse(
            failed: failed ?? self.failed,
            manualUpdate: manualUpdate ?? self.manualUpdate,
            updated: updated ?? self.updated
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - PushProductEditsResponseFailed
struct PushProductEditsResponseFailed: Codable, Equatable, Sendable {
    let error: String
    let platform: String

    enum CodingKeys: String, CodingKey {
        case error = "error"
        case platform = "platform"
    }
}

// MARK: PushProductEditsResponseFailed convenience initializers and mutators

extension PushProductEditsResponseFailed {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(PushProductEditsResponseFailed.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        error: String? = nil,
        platform: String? = nil
    ) -> PushProductEditsResponseFailed {
        return PushProductEditsResponseFailed(
            error: error ?? self.error,
            platform: platform ?? self.platform
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - ReassignSaleStageRequest
struct ReassignSaleStageRequest: Codable, Equatable, Sendable {
    let fromKey: String
    let toKey: String

    enum CodingKeys: String, CodingKey {
        case fromKey = "fromKey"
        case toKey = "toKey"
    }
}

// MARK: ReassignSaleStageRequest convenience initializers and mutators

extension ReassignSaleStageRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(ReassignSaleStageRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        fromKey: String? = nil,
        toKey: String? = nil
    ) -> ReassignSaleStageRequest {
        return ReassignSaleStageRequest(
            fromKey: fromKey ?? self.fromKey,
            toKey: toKey ?? self.toKey
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - ReassignSaleStageResponse
struct ReassignSaleStageResponse: Codable, Equatable, Sendable {
    let count: Int
    let success: Bool

    enum CodingKeys: String, CodingKey {
        case count = "count"
        case success = "success"
    }
}

// MARK: ReassignSaleStageResponse convenience initializers and mutators

extension ReassignSaleStageResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(ReassignSaleStageResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        count: Int? = nil,
        success: Bool? = nil
    ) -> ReassignSaleStageResponse {
        return ReassignSaleStageResponse(
            count: count ?? self.count,
            success: success ?? self.success
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - RecordMercariSalesBatchRequest
struct RecordMercariSalesBatchRequest: Codable, Equatable, Sendable {
    let allowUnlinked: Bool?
    let items: [MercariBatchRow]?
    let links: [String: LinkValue]?
    let rawItems: [MercariBatchRow]?

    enum CodingKeys: String, CodingKey {
        case allowUnlinked = "allowUnlinked"
        case items = "items"
        case links = "links"
        case rawItems = "rawItems"
    }
}

// MARK: RecordMercariSalesBatchRequest convenience initializers and mutators

extension RecordMercariSalesBatchRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(RecordMercariSalesBatchRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        allowUnlinked: Bool?? = nil,
        items: [MercariBatchRow]?? = nil,
        links: [String: LinkValue]?? = nil,
        rawItems: [MercariBatchRow]?? = nil
    ) -> RecordMercariSalesBatchRequest {
        return RecordMercariSalesBatchRequest(
            allowUnlinked: allowUnlinked ?? self.allowUnlinked,
            items: items ?? self.items,
            links: links ?? self.links,
            rawItems: rawItems ?? self.rawItems
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - LinkValue
struct LinkValue: Codable, Equatable, Sendable {
    let productId: String
    let variantSku: String?

    enum CodingKeys: String, CodingKey {
        case productId = "productId"
        case variantSku = "variantSku"
    }
}

// MARK: LinkValue convenience initializers and mutators

extension LinkValue {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(LinkValue.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        productId: String? = nil,
        variantSku: String?? = nil
    ) -> LinkValue {
        return LinkValue(
            productId: productId ?? self.productId,
            variantSku: variantSku ?? self.variantSku
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - RecordMercariSalesBatchResponse
struct RecordMercariSalesBatchResponse: Codable, Equatable, Sendable {
    let duplicates: Int
    let recorded: Int
    let results: [MercariBatchResult]
    let unmatched: Int

    enum CodingKeys: String, CodingKey {
        case duplicates = "duplicates"
        case recorded = "recorded"
        case results = "results"
        case unmatched = "unmatched"
    }
}

// MARK: RecordMercariSalesBatchResponse convenience initializers and mutators

extension RecordMercariSalesBatchResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(RecordMercariSalesBatchResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        duplicates: Int? = nil,
        recorded: Int? = nil,
        results: [MercariBatchResult]? = nil,
        unmatched: Int? = nil
    ) -> RecordMercariSalesBatchResponse {
        return RecordMercariSalesBatchResponse(
            duplicates: duplicates ?? self.duplicates,
            recorded: recorded ?? self.recorded,
            results: results ?? self.results,
            unmatched: unmatched ?? self.unmatched
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - RecordSaleRequest
struct RecordSaleRequest: Codable, Equatable, Sendable {
    let buyerAddress: RecordSaleRequestBuyerAddress?
    let buyerName: String?
    let carrier: SaleCarrier?
    let cascade: Bool?
    let externalUrl: String?
    let listingTitle: String?
    let notes: String?
    let platform: DecrementAndCascadeRequestPlatform
    let platformItemId: String?
    let platformOrderId: String?
    let productId: String?
    let quantity: Int?
    let shippingLabelCost: Double?
    let shippingRevenue: Double?
    let soldAt: SoldAtUnion?
    let soldPrice: Double
    let takeHome: Double?
    let trackingNumber: String?
    let variantSku: String?

    enum CodingKeys: String, CodingKey {
        case buyerAddress = "buyerAddress"
        case buyerName = "buyerName"
        case carrier = "carrier"
        case cascade = "cascade"
        case externalUrl = "externalUrl"
        case listingTitle = "listingTitle"
        case notes = "notes"
        case platform = "platform"
        case platformItemId = "platformItemId"
        case platformOrderId = "platformOrderId"
        case productId = "productId"
        case quantity = "quantity"
        case shippingLabelCost = "shippingLabelCost"
        case shippingRevenue = "shippingRevenue"
        case soldAt = "soldAt"
        case soldPrice = "soldPrice"
        case takeHome = "takeHome"
        case trackingNumber = "trackingNumber"
        case variantSku = "variantSku"
    }
}

// MARK: RecordSaleRequest convenience initializers and mutators

extension RecordSaleRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(RecordSaleRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        buyerAddress: RecordSaleRequestBuyerAddress?? = nil,
        buyerName: String?? = nil,
        carrier: SaleCarrier?? = nil,
        cascade: Bool?? = nil,
        externalUrl: String?? = nil,
        listingTitle: String?? = nil,
        notes: String?? = nil,
        platform: DecrementAndCascadeRequestPlatform? = nil,
        platformItemId: String?? = nil,
        platformOrderId: String?? = nil,
        productId: String?? = nil,
        quantity: Int?? = nil,
        shippingLabelCost: Double?? = nil,
        shippingRevenue: Double?? = nil,
        soldAt: SoldAtUnion?? = nil,
        soldPrice: Double? = nil,
        takeHome: Double?? = nil,
        trackingNumber: String?? = nil,
        variantSku: String?? = nil
    ) -> RecordSaleRequest {
        return RecordSaleRequest(
            buyerAddress: buyerAddress ?? self.buyerAddress,
            buyerName: buyerName ?? self.buyerName,
            carrier: carrier ?? self.carrier,
            cascade: cascade ?? self.cascade,
            externalUrl: externalUrl ?? self.externalUrl,
            listingTitle: listingTitle ?? self.listingTitle,
            notes: notes ?? self.notes,
            platform: platform ?? self.platform,
            platformItemId: platformItemId ?? self.platformItemId,
            platformOrderId: platformOrderId ?? self.platformOrderId,
            productId: productId ?? self.productId,
            quantity: quantity ?? self.quantity,
            shippingLabelCost: shippingLabelCost ?? self.shippingLabelCost,
            shippingRevenue: shippingRevenue ?? self.shippingRevenue,
            soldAt: soldAt ?? self.soldAt,
            soldPrice: soldPrice ?? self.soldPrice,
            takeHome: takeHome ?? self.takeHome,
            trackingNumber: trackingNumber ?? self.trackingNumber,
            variantSku: variantSku ?? self.variantSku
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - RecordSaleRequestBuyerAddress
struct RecordSaleRequestBuyerAddress: Codable, Equatable, Sendable {
    let city: String?
    let country: String?
    let line1: String?
    let line2: String?
    let name: String?
    let state: String?
    let zip: String?

    enum CodingKeys: String, CodingKey {
        case city = "city"
        case country = "country"
        case line1 = "line1"
        case line2 = "line2"
        case name = "name"
        case state = "state"
        case zip = "zip"
    }
}

// MARK: RecordSaleRequestBuyerAddress convenience initializers and mutators

extension RecordSaleRequestBuyerAddress {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(RecordSaleRequestBuyerAddress.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        city: String?? = nil,
        country: String?? = nil,
        line1: String?? = nil,
        line2: String?? = nil,
        name: String?? = nil,
        state: String?? = nil,
        zip: String?? = nil
    ) -> RecordSaleRequestBuyerAddress {
        return RecordSaleRequestBuyerAddress(
            city: city ?? self.city,
            country: country ?? self.country,
            line1: line1 ?? self.line1,
            line2: line2 ?? self.line2,
            name: name ?? self.name,
            state: state ?? self.state,
            zip: zip ?? self.zip
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

enum SaleCarrier: String, Codable, Equatable, Sendable {
    case dhl = "DHL"
    case fedEx = "FedEx"
    case other = "other"
    case ups = "UPS"
    case usps = "USPS"
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - RecordSaleResponse
struct RecordSaleResponse: Codable, Equatable, Sendable {
    let cascade: RecordSaleResponseCascade?
    let created: Bool
    let saleId: String

    enum CodingKeys: String, CodingKey {
        case cascade = "cascade"
        case created = "created"
        case saleId = "saleId"
    }
}

// MARK: RecordSaleResponse convenience initializers and mutators

extension RecordSaleResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(RecordSaleResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        cascade: RecordSaleResponseCascade?? = nil,
        created: Bool? = nil,
        saleId: String? = nil
    ) -> RecordSaleResponse {
        return RecordSaleResponse(
            cascade: cascade ?? self.cascade,
            created: created ?? self.created,
            saleId: saleId ?? self.saleId
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - RecordSaleResponseCascade
struct RecordSaleResponseCascade: Codable, Equatable, Sendable {
    let newQuantity: Int?
    let platforms: [String: PlatformValue]
    let previousQuantity: Int?
    let productId: String?
    let soldOut: Bool

    enum CodingKeys: String, CodingKey {
        case newQuantity = "newQuantity"
        case platforms = "platforms"
        case previousQuantity = "previousQuantity"
        case productId = "productId"
        case soldOut = "soldOut"
    }
}

// MARK: RecordSaleResponseCascade convenience initializers and mutators

extension RecordSaleResponseCascade {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(RecordSaleResponseCascade.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        newQuantity: Int?? = nil,
        platforms: [String: PlatformValue]? = nil,
        previousQuantity: Int?? = nil,
        productId: String?? = nil,
        soldOut: Bool? = nil
    ) -> RecordSaleResponseCascade {
        return RecordSaleResponseCascade(
            newQuantity: newQuantity ?? self.newQuantity,
            platforms: platforms ?? self.platforms,
            previousQuantity: previousQuantity ?? self.previousQuantity,
            productId: productId ?? self.productId,
            soldOut: soldOut ?? self.soldOut
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - RecordWeverseOrderPlacedRequest
struct RecordWeverseOrderPlacedRequest: Codable, Equatable, Sendable {
    let costPaid: Double
    let orderNumber: String
    let taskId: String

    enum CodingKeys: String, CodingKey {
        case costPaid = "costPaid"
        case orderNumber = "orderNumber"
        case taskId = "taskId"
    }
}

// MARK: RecordWeverseOrderPlacedRequest convenience initializers and mutators

extension RecordWeverseOrderPlacedRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(RecordWeverseOrderPlacedRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        costPaid: Double? = nil,
        orderNumber: String? = nil,
        taskId: String? = nil
    ) -> RecordWeverseOrderPlacedRequest {
        return RecordWeverseOrderPlacedRequest(
            costPaid: costPaid ?? self.costPaid,
            orderNumber: orderNumber ?? self.orderNumber,
            taskId: taskId ?? self.taskId
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - RecordWeverseOrderPlacedResponse
struct RecordWeverseOrderPlacedResponse: Codable, Equatable, Sendable {
    let success: Bool

    enum CodingKeys: String, CodingKey {
        case success = "success"
    }
}

// MARK: RecordWeverseOrderPlacedResponse convenience initializers and mutators

extension RecordWeverseOrderPlacedResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(RecordWeverseOrderPlacedResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        success: Bool? = nil
    ) -> RecordWeverseOrderPlacedResponse {
        return RecordWeverseOrderPlacedResponse(
            success: success ?? self.success
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - RemovePhotoBackgroundRequest
struct RemovePhotoBackgroundRequest: Codable, Equatable, Sendable {
    let imageBase64: String?
    let mimeType: String?
    let photoUrl: String?

    enum CodingKeys: String, CodingKey {
        case imageBase64 = "imageBase64"
        case mimeType = "mimeType"
        case photoUrl = "photoUrl"
    }
}

// MARK: RemovePhotoBackgroundRequest convenience initializers and mutators

extension RemovePhotoBackgroundRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(RemovePhotoBackgroundRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        imageBase64: String?? = nil,
        mimeType: String?? = nil,
        photoUrl: String?? = nil
    ) -> RemovePhotoBackgroundRequest {
        return RemovePhotoBackgroundRequest(
            imageBase64: imageBase64 ?? self.imageBase64,
            mimeType: mimeType ?? self.mimeType,
            photoUrl: photoUrl ?? self.photoUrl
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - RemovePhotoBackgroundResponse
struct RemovePhotoBackgroundResponse: Codable, Equatable, Sendable {
    let imageBase64: String?
    let mimeType: String?
    let url: String?

    enum CodingKeys: String, CodingKey {
        case imageBase64 = "imageBase64"
        case mimeType = "mimeType"
        case url = "url"
    }
}

// MARK: RemovePhotoBackgroundResponse convenience initializers and mutators

extension RemovePhotoBackgroundResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(RemovePhotoBackgroundResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        imageBase64: String?? = nil,
        mimeType: String?? = nil,
        url: String?? = nil
    ) -> RemovePhotoBackgroundResponse {
        return RemovePhotoBackgroundResponse(
            imageBase64: imageBase64 ?? self.imageBase64,
            mimeType: mimeType ?? self.mimeType,
            url: url ?? self.url
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - RemoveProductBackgroundsRequest
struct RemoveProductBackgroundsRequest: Codable, Equatable, Sendable {
    let productId: String
    let which: BackgroundScope

    enum CodingKeys: String, CodingKey {
        case productId = "productId"
        case which = "which"
    }
}

// MARK: RemoveProductBackgroundsRequest convenience initializers and mutators

extension RemoveProductBackgroundsRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(RemoveProductBackgroundsRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        productId: String? = nil,
        which: BackgroundScope? = nil
    ) -> RemoveProductBackgroundsRequest {
        return RemoveProductBackgroundsRequest(
            productId: productId ?? self.productId,
            which: which ?? self.which
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - RemoveProductBackgroundsResponse
struct RemoveProductBackgroundsResponse: Codable, Equatable, Sendable {
    let platforms: [String: PlatformOutcome]
    let productId: String
    let replaced: [PhotoSwap]
    let warnings: [String]

    enum CodingKeys: String, CodingKey {
        case platforms = "platforms"
        case productId = "productId"
        case replaced = "replaced"
        case warnings = "warnings"
    }
}

// MARK: RemoveProductBackgroundsResponse convenience initializers and mutators

extension RemoveProductBackgroundsResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(RemoveProductBackgroundsResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        platforms: [String: PlatformOutcome]? = nil,
        productId: String? = nil,
        replaced: [PhotoSwap]? = nil,
        warnings: [String]? = nil
    ) -> RemoveProductBackgroundsResponse {
        return RemoveProductBackgroundsResponse(
            platforms: platforms ?? self.platforms,
            productId: productId ?? self.productId,
            replaced: replaced ?? self.replaced,
            warnings: warnings ?? self.warnings
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - RestockAndCascadeRequest
struct RestockAndCascadeRequest: Codable, Equatable, Sendable {
    let productId: String
    let quantity: Int
    let variantSku: String?

    enum CodingKeys: String, CodingKey {
        case productId = "productId"
        case quantity = "quantity"
        case variantSku = "variantSku"
    }
}

// MARK: RestockAndCascadeRequest convenience initializers and mutators

extension RestockAndCascadeRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(RestockAndCascadeRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        productId: String? = nil,
        quantity: Int? = nil,
        variantSku: String?? = nil
    ) -> RestockAndCascadeRequest {
        return RestockAndCascadeRequest(
            productId: productId ?? self.productId,
            quantity: quantity ?? self.quantity,
            variantSku: variantSku ?? self.variantSku
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - RestockAndCascadeResponse
struct RestockAndCascadeResponse: Codable, Equatable, Sendable {
    let success: Bool

    enum CodingKeys: String, CodingKey {
        case success = "success"
    }
}

// MARK: RestockAndCascadeResponse convenience initializers and mutators

extension RestockAndCascadeResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(RestockAndCascadeResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        success: Bool? = nil
    ) -> RestockAndCascadeResponse {
        return RestockAndCascadeResponse(
            success: success ?? self.success
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - ReviewMercariSalesRequest
struct ReviewMercariSalesRequest: Codable, Equatable, Sendable {
    let autoImport: Bool?
    let items: [ReviewMercariSalesRequestItem]
    let recordLinked: Bool?

    enum CodingKeys: String, CodingKey {
        case autoImport = "autoImport"
        case items = "items"
        case recordLinked = "recordLinked"
    }
}

// MARK: ReviewMercariSalesRequest convenience initializers and mutators

extension ReviewMercariSalesRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(ReviewMercariSalesRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        autoImport: Bool?? = nil,
        items: [ReviewMercariSalesRequestItem]? = nil,
        recordLinked: Bool?? = nil
    ) -> ReviewMercariSalesRequest {
        return ReviewMercariSalesRequest(
            autoImport: autoImport ?? self.autoImport,
            items: items ?? self.items,
            recordLinked: recordLinked ?? self.recordLinked
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - ReviewMercariSalesRequestItem
struct ReviewMercariSalesRequestItem: Codable, Equatable, Sendable {
    let mercariItemId: String

    enum CodingKeys: String, CodingKey {
        case mercariItemId = "mercariItemId"
    }
}

// MARK: ReviewMercariSalesRequestItem convenience initializers and mutators

extension ReviewMercariSalesRequestItem {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(ReviewMercariSalesRequestItem.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        mercariItemId: String? = nil
    ) -> ReviewMercariSalesRequestItem {
        return ReviewMercariSalesRequestItem(
            mercariItemId: mercariItemId ?? self.mercariItemId
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - ReviewMercariSalesResponse
struct ReviewMercariSalesResponse: Codable, Equatable, Sendable {
    let autoRecorded: Int?
    let firstRecordedIndex: Int?
    let inbox: ReviewMercariSalesResponseInbox?
    let rows: [MercariReviewRow]

    enum CodingKeys: String, CodingKey {
        case autoRecorded = "autoRecorded"
        case firstRecordedIndex = "firstRecordedIndex"
        case inbox = "inbox"
        case rows = "rows"
    }
}

// MARK: ReviewMercariSalesResponse convenience initializers and mutators

extension ReviewMercariSalesResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(ReviewMercariSalesResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        autoRecorded: Int?? = nil,
        firstRecordedIndex: Int?? = nil,
        inbox: ReviewMercariSalesResponseInbox?? = nil,
        rows: [MercariReviewRow]? = nil
    ) -> ReviewMercariSalesResponse {
        return ReviewMercariSalesResponse(
            autoRecorded: autoRecorded ?? self.autoRecorded,
            firstRecordedIndex: firstRecordedIndex ?? self.firstRecordedIndex,
            inbox: inbox ?? self.inbox,
            rows: rows ?? self.rows
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - ReviewMercariSalesResponseInbox
struct ReviewMercariSalesResponseInbox: Codable, Equatable, Sendable {
    let discarded: [PurpleDiscarded]
    let pending: [PurplePending]

    enum CodingKeys: String, CodingKey {
        case discarded = "discarded"
        case pending = "pending"
    }
}

// MARK: ReviewMercariSalesResponseInbox convenience initializers and mutators

extension ReviewMercariSalesResponseInbox {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(ReviewMercariSalesResponseInbox.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        discarded: [PurpleDiscarded]? = nil,
        pending: [PurplePending]? = nil
    ) -> ReviewMercariSalesResponseInbox {
        return ReviewMercariSalesResponseInbox(
            discarded: discarded ?? self.discarded,
            pending: pending ?? self.pending
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - PurpleDiscarded
struct PurpleDiscarded: Codable, Equatable, Sendable {
    let inboxState: InboxState
    let item: TentacledItem
    let missing: [Missing]
    let productId: String?
    let productTitle: String?
    let suggestedProductId: String?
    let suggestedProductTitle: String?
    let variantSku: String?

    enum CodingKeys: String, CodingKey {
        case inboxState = "inboxState"
        case item = "item"
        case missing = "missing"
        case productId = "productId"
        case productTitle = "productTitle"
        case suggestedProductId = "suggestedProductId"
        case suggestedProductTitle = "suggestedProductTitle"
        case variantSku = "variantSku"
    }
}

// MARK: PurpleDiscarded convenience initializers and mutators

extension PurpleDiscarded {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(PurpleDiscarded.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        inboxState: InboxState? = nil,
        item: TentacledItem? = nil,
        missing: [Missing]? = nil,
        productId: String?? = nil,
        productTitle: String?? = nil,
        suggestedProductId: String?? = nil,
        suggestedProductTitle: String?? = nil,
        variantSku: String?? = nil
    ) -> PurpleDiscarded {
        return PurpleDiscarded(
            inboxState: inboxState ?? self.inboxState,
            item: item ?? self.item,
            missing: missing ?? self.missing,
            productId: productId ?? self.productId,
            productTitle: productTitle ?? self.productTitle,
            suggestedProductId: suggestedProductId ?? self.suggestedProductId,
            suggestedProductTitle: suggestedProductTitle ?? self.suggestedProductTitle,
            variantSku: variantSku ?? self.variantSku
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - TentacledItem
struct TentacledItem: Codable, Equatable, Sendable {
    let buyerName: String?
    let mercariItemId: String
    let mercariOrderId: String?
    let priceSoldFor: Double?
    let quantity: Int?
    let shippingRevenue: Double?
    let soldAt: SoldAtUnion?
    let soldDate: String?
    let soldDateText: String?
    let status: ItemStatus?
    let takeHome: Double?
    let thumbnailUrl: String?
    let title: String?
    let trackingNumber: String?

    enum CodingKeys: String, CodingKey {
        case buyerName = "buyerName"
        case mercariItemId = "mercariItemId"
        case mercariOrderId = "mercariOrderId"
        case priceSoldFor = "priceSoldFor"
        case quantity = "quantity"
        case shippingRevenue = "shippingRevenue"
        case soldAt = "soldAt"
        case soldDate = "soldDate"
        case soldDateText = "soldDateText"
        case status = "status"
        case takeHome = "takeHome"
        case thumbnailUrl = "thumbnailUrl"
        case title = "title"
        case trackingNumber = "trackingNumber"
    }
}

// MARK: TentacledItem convenience initializers and mutators

extension TentacledItem {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(TentacledItem.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        buyerName: String?? = nil,
        mercariItemId: String? = nil,
        mercariOrderId: String?? = nil,
        priceSoldFor: Double?? = nil,
        quantity: Int?? = nil,
        shippingRevenue: Double?? = nil,
        soldAt: SoldAtUnion?? = nil,
        soldDate: String?? = nil,
        soldDateText: String?? = nil,
        status: ItemStatus?? = nil,
        takeHome: Double?? = nil,
        thumbnailUrl: String?? = nil,
        title: String?? = nil,
        trackingNumber: String?? = nil
    ) -> TentacledItem {
        return TentacledItem(
            buyerName: buyerName ?? self.buyerName,
            mercariItemId: mercariItemId ?? self.mercariItemId,
            mercariOrderId: mercariOrderId ?? self.mercariOrderId,
            priceSoldFor: priceSoldFor ?? self.priceSoldFor,
            quantity: quantity ?? self.quantity,
            shippingRevenue: shippingRevenue ?? self.shippingRevenue,
            soldAt: soldAt ?? self.soldAt,
            soldDate: soldDate ?? self.soldDate,
            soldDateText: soldDateText ?? self.soldDateText,
            status: status ?? self.status,
            takeHome: takeHome ?? self.takeHome,
            thumbnailUrl: thumbnailUrl ?? self.thumbnailUrl,
            title: title ?? self.title,
            trackingNumber: trackingNumber ?? self.trackingNumber
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - PurplePending
struct PurplePending: Codable, Equatable, Sendable {
    let inboxState: InboxState
    let item: StickyItem
    let missing: [Missing]
    let productId: String?
    let productTitle: String?
    let suggestedProductId: String?
    let suggestedProductTitle: String?
    let variantSku: String?

    enum CodingKeys: String, CodingKey {
        case inboxState = "inboxState"
        case item = "item"
        case missing = "missing"
        case productId = "productId"
        case productTitle = "productTitle"
        case suggestedProductId = "suggestedProductId"
        case suggestedProductTitle = "suggestedProductTitle"
        case variantSku = "variantSku"
    }
}

// MARK: PurplePending convenience initializers and mutators

extension PurplePending {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(PurplePending.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        inboxState: InboxState? = nil,
        item: StickyItem? = nil,
        missing: [Missing]? = nil,
        productId: String?? = nil,
        productTitle: String?? = nil,
        suggestedProductId: String?? = nil,
        suggestedProductTitle: String?? = nil,
        variantSku: String?? = nil
    ) -> PurplePending {
        return PurplePending(
            inboxState: inboxState ?? self.inboxState,
            item: item ?? self.item,
            missing: missing ?? self.missing,
            productId: productId ?? self.productId,
            productTitle: productTitle ?? self.productTitle,
            suggestedProductId: suggestedProductId ?? self.suggestedProductId,
            suggestedProductTitle: suggestedProductTitle ?? self.suggestedProductTitle,
            variantSku: variantSku ?? self.variantSku
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - StickyItem
struct StickyItem: Codable, Equatable, Sendable {
    let buyerName: String?
    let mercariItemId: String
    let mercariOrderId: String?
    let priceSoldFor: Double?
    let quantity: Int?
    let shippingRevenue: Double?
    let soldAt: SoldAtUnion?
    let soldDate: String?
    let soldDateText: String?
    let status: ItemStatus?
    let takeHome: Double?
    let thumbnailUrl: String?
    let title: String?
    let trackingNumber: String?

    enum CodingKeys: String, CodingKey {
        case buyerName = "buyerName"
        case mercariItemId = "mercariItemId"
        case mercariOrderId = "mercariOrderId"
        case priceSoldFor = "priceSoldFor"
        case quantity = "quantity"
        case shippingRevenue = "shippingRevenue"
        case soldAt = "soldAt"
        case soldDate = "soldDate"
        case soldDateText = "soldDateText"
        case status = "status"
        case takeHome = "takeHome"
        case thumbnailUrl = "thumbnailUrl"
        case title = "title"
        case trackingNumber = "trackingNumber"
    }
}

// MARK: StickyItem convenience initializers and mutators

extension StickyItem {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(StickyItem.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        buyerName: String?? = nil,
        mercariItemId: String? = nil,
        mercariOrderId: String?? = nil,
        priceSoldFor: Double?? = nil,
        quantity: Int?? = nil,
        shippingRevenue: Double?? = nil,
        soldAt: SoldAtUnion?? = nil,
        soldDate: String?? = nil,
        soldDateText: String?? = nil,
        status: ItemStatus?? = nil,
        takeHome: Double?? = nil,
        thumbnailUrl: String?? = nil,
        title: String?? = nil,
        trackingNumber: String?? = nil
    ) -> StickyItem {
        return StickyItem(
            buyerName: buyerName ?? self.buyerName,
            mercariItemId: mercariItemId ?? self.mercariItemId,
            mercariOrderId: mercariOrderId ?? self.mercariOrderId,
            priceSoldFor: priceSoldFor ?? self.priceSoldFor,
            quantity: quantity ?? self.quantity,
            shippingRevenue: shippingRevenue ?? self.shippingRevenue,
            soldAt: soldAt ?? self.soldAt,
            soldDate: soldDate ?? self.soldDate,
            soldDateText: soldDateText ?? self.soldDateText,
            status: status ?? self.status,
            takeHome: takeHome ?? self.takeHome,
            thumbnailUrl: thumbnailUrl ?? self.thumbnailUrl,
            title: title ?? self.title,
            trackingNumber: trackingNumber ?? self.trackingNumber
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - SaleDoc
struct SaleDoc: Codable, Equatable, Sendable {
    let actualCostPaid: Double?
    let buyerAddress: SaleDocBuyerAddress?
    let buyerName: String?
    let carrier: SaleCarrier?
    let coverPhotoPath: String?
    let createdAt: SaleDocCreatedAt
    let deletedAt: DeletedAt?
    let externalUrl: String?
    let isDeleted: Bool?
    let listingTitle: String?
    let notes: String?
    let platform: DecrementAndCascadeRequestPlatform
    let platformItemId: String?
    let platformOrderId: String?
    let priceSoldFor: Double
    let productId: String?
    let productTags: [String]?
    let quantity: Int?
    let shippedAt: ShippedAt?
    let shippingLabelCost: Double?
    let shippingRevenue: Double?
    let soldAt: SoldAt
    let source: SaleDocSource?
    let status: String
    let takeHome: Double?
    let thumbnailUrl: String?
    let trackingNumber: String?
    let updatedAt: UpdatedAt
    let userId: String
    let variantOptionValues: [String: String]?
    let variantSku: String?

    enum CodingKeys: String, CodingKey {
        case actualCostPaid = "actualCostPaid"
        case buyerAddress = "buyerAddress"
        case buyerName = "buyerName"
        case carrier = "carrier"
        case coverPhotoPath = "coverPhotoPath"
        case createdAt = "createdAt"
        case deletedAt = "deletedAt"
        case externalUrl = "externalUrl"
        case isDeleted = "isDeleted"
        case listingTitle = "listingTitle"
        case notes = "notes"
        case platform = "platform"
        case platformItemId = "platformItemId"
        case platformOrderId = "platformOrderId"
        case priceSoldFor = "priceSoldFor"
        case productId = "productId"
        case productTags = "productTags"
        case quantity = "quantity"
        case shippedAt = "shippedAt"
        case shippingLabelCost = "shippingLabelCost"
        case shippingRevenue = "shippingRevenue"
        case soldAt = "soldAt"
        case source = "source"
        case status = "status"
        case takeHome = "takeHome"
        case thumbnailUrl = "thumbnailUrl"
        case trackingNumber = "trackingNumber"
        case updatedAt = "updatedAt"
        case userId = "userId"
        case variantOptionValues = "variantOptionValues"
        case variantSku = "variantSku"
    }
}

// MARK: SaleDoc convenience initializers and mutators

extension SaleDoc {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(SaleDoc.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        actualCostPaid: Double?? = nil,
        buyerAddress: SaleDocBuyerAddress?? = nil,
        buyerName: String?? = nil,
        carrier: SaleCarrier?? = nil,
        coverPhotoPath: String?? = nil,
        createdAt: SaleDocCreatedAt? = nil,
        deletedAt: DeletedAt?? = nil,
        externalUrl: String?? = nil,
        isDeleted: Bool?? = nil,
        listingTitle: String?? = nil,
        notes: String?? = nil,
        platform: DecrementAndCascadeRequestPlatform? = nil,
        platformItemId: String?? = nil,
        platformOrderId: String?? = nil,
        priceSoldFor: Double? = nil,
        productId: String?? = nil,
        productTags: [String]?? = nil,
        quantity: Int?? = nil,
        shippedAt: ShippedAt?? = nil,
        shippingLabelCost: Double?? = nil,
        shippingRevenue: Double?? = nil,
        soldAt: SoldAt? = nil,
        source: SaleDocSource?? = nil,
        status: String? = nil,
        takeHome: Double?? = nil,
        thumbnailUrl: String?? = nil,
        trackingNumber: String?? = nil,
        updatedAt: UpdatedAt? = nil,
        userId: String? = nil,
        variantOptionValues: [String: String]?? = nil,
        variantSku: String?? = nil
    ) -> SaleDoc {
        return SaleDoc(
            actualCostPaid: actualCostPaid ?? self.actualCostPaid,
            buyerAddress: buyerAddress ?? self.buyerAddress,
            buyerName: buyerName ?? self.buyerName,
            carrier: carrier ?? self.carrier,
            coverPhotoPath: coverPhotoPath ?? self.coverPhotoPath,
            createdAt: createdAt ?? self.createdAt,
            deletedAt: deletedAt ?? self.deletedAt,
            externalUrl: externalUrl ?? self.externalUrl,
            isDeleted: isDeleted ?? self.isDeleted,
            listingTitle: listingTitle ?? self.listingTitle,
            notes: notes ?? self.notes,
            platform: platform ?? self.platform,
            platformItemId: platformItemId ?? self.platformItemId,
            platformOrderId: platformOrderId ?? self.platformOrderId,
            priceSoldFor: priceSoldFor ?? self.priceSoldFor,
            productId: productId ?? self.productId,
            productTags: productTags ?? self.productTags,
            quantity: quantity ?? self.quantity,
            shippedAt: shippedAt ?? self.shippedAt,
            shippingLabelCost: shippingLabelCost ?? self.shippingLabelCost,
            shippingRevenue: shippingRevenue ?? self.shippingRevenue,
            soldAt: soldAt ?? self.soldAt,
            source: source ?? self.source,
            status: status ?? self.status,
            takeHome: takeHome ?? self.takeHome,
            thumbnailUrl: thumbnailUrl ?? self.thumbnailUrl,
            trackingNumber: trackingNumber ?? self.trackingNumber,
            updatedAt: updatedAt ?? self.updatedAt,
            userId: userId ?? self.userId,
            variantOptionValues: variantOptionValues ?? self.variantOptionValues,
            variantSku: variantSku ?? self.variantSku
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - SaleDocBuyerAddress
struct SaleDocBuyerAddress: Codable, Equatable, Sendable {
    let city: String?
    let country: String?
    let line1: String?
    let line2: String?
    let name: String?
    let state: String?
    let zip: String?

    enum CodingKeys: String, CodingKey {
        case city = "city"
        case country = "country"
        case line1 = "line1"
        case line2 = "line2"
        case name = "name"
        case state = "state"
        case zip = "zip"
    }
}

// MARK: SaleDocBuyerAddress convenience initializers and mutators

extension SaleDocBuyerAddress {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(SaleDocBuyerAddress.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        city: String?? = nil,
        country: String?? = nil,
        line1: String?? = nil,
        line2: String?? = nil,
        name: String?? = nil,
        state: String?? = nil,
        zip: String?? = nil
    ) -> SaleDocBuyerAddress {
        return SaleDocBuyerAddress(
            city: city ?? self.city,
            country: country ?? self.country,
            line1: line1 ?? self.line1,
            line2: line2 ?? self.line2,
            name: name ?? self.name,
            state: state ?? self.state,
            zip: zip ?? self.zip
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - SaleDocCreatedAt
struct SaleDocCreatedAt: Codable, Equatable, Sendable {
    let nanoseconds: Int
    let seconds: Int

    enum CodingKeys: String, CodingKey {
        case nanoseconds = "_nanoseconds"
        case seconds = "_seconds"
    }
}

// MARK: SaleDocCreatedAt convenience initializers and mutators

extension SaleDocCreatedAt {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(SaleDocCreatedAt.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        nanoseconds: Int? = nil,
        seconds: Int? = nil
    ) -> SaleDocCreatedAt {
        return SaleDocCreatedAt(
            nanoseconds: nanoseconds ?? self.nanoseconds,
            seconds: seconds ?? self.seconds
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - DeletedAt
struct DeletedAt: Codable, Equatable, Sendable {
    let nanoseconds: Int
    let seconds: Int

    enum CodingKeys: String, CodingKey {
        case nanoseconds = "_nanoseconds"
        case seconds = "_seconds"
    }
}

// MARK: DeletedAt convenience initializers and mutators

extension DeletedAt {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(DeletedAt.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        nanoseconds: Int? = nil,
        seconds: Int? = nil
    ) -> DeletedAt {
        return DeletedAt(
            nanoseconds: nanoseconds ?? self.nanoseconds,
            seconds: seconds ?? self.seconds
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - ShippedAt
struct ShippedAt: Codable, Equatable, Sendable {
    let nanoseconds: Int
    let seconds: Int

    enum CodingKeys: String, CodingKey {
        case nanoseconds = "_nanoseconds"
        case seconds = "_seconds"
    }
}

// MARK: ShippedAt convenience initializers and mutators

extension ShippedAt {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(ShippedAt.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        nanoseconds: Int? = nil,
        seconds: Int? = nil
    ) -> ShippedAt {
        return ShippedAt(
            nanoseconds: nanoseconds ?? self.nanoseconds,
            seconds: seconds ?? self.seconds
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - SoldAt
struct SoldAt: Codable, Equatable, Sendable {
    let nanoseconds: Int
    let seconds: Int

    enum CodingKeys: String, CodingKey {
        case nanoseconds = "_nanoseconds"
        case seconds = "_seconds"
    }
}

// MARK: SoldAt convenience initializers and mutators

extension SoldAt {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(SoldAt.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        nanoseconds: Int? = nil,
        seconds: Int? = nil
    ) -> SoldAt {
        return SoldAt(
            nanoseconds: nanoseconds ?? self.nanoseconds,
            seconds: seconds ?? self.seconds
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

enum SaleDocSource: String, Codable, Equatable, Sendable {
    case crossPostDrift = "cross-post-drift"
    case ebayPoll = "ebay-poll"
    case etsyPoll = "etsy-poll"
    case manual = "manual"
    case mercariScan = "mercari-scan"
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - UpdatedAt
struct UpdatedAt: Codable, Equatable, Sendable {
    let nanoseconds: Int
    let seconds: Int

    enum CodingKeys: String, CodingKey {
        case nanoseconds = "_nanoseconds"
        case seconds = "_seconds"
    }
}

// MARK: UpdatedAt convenience initializers and mutators

extension UpdatedAt {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(UpdatedAt.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        nanoseconds: Int? = nil,
        seconds: Int? = nil
    ) -> UpdatedAt {
        return UpdatedAt(
            nanoseconds: nanoseconds ?? self.nanoseconds,
            seconds: seconds ?? self.seconds
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - SetMercariSalesDiscardedRequest
struct SetMercariSalesDiscardedRequest: Codable, Equatable, Sendable {
    let discarded: Bool
    let items: [SetMercariSalesDiscardedRequestItem]

    enum CodingKeys: String, CodingKey {
        case discarded = "discarded"
        case items = "items"
    }
}

// MARK: SetMercariSalesDiscardedRequest convenience initializers and mutators

extension SetMercariSalesDiscardedRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(SetMercariSalesDiscardedRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        discarded: Bool? = nil,
        items: [SetMercariSalesDiscardedRequestItem]? = nil
    ) -> SetMercariSalesDiscardedRequest {
        return SetMercariSalesDiscardedRequest(
            discarded: discarded ?? self.discarded,
            items: items ?? self.items
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - SetMercariSalesDiscardedRequestItem
struct SetMercariSalesDiscardedRequestItem: Codable, Equatable, Sendable {
    let mercariItemId: String
    let mercariOrderId: String?
    let priceSoldFor: Double?
    let title: String?

    enum CodingKeys: String, CodingKey {
        case mercariItemId = "mercariItemId"
        case mercariOrderId = "mercariOrderId"
        case priceSoldFor = "priceSoldFor"
        case title = "title"
    }
}

// MARK: SetMercariSalesDiscardedRequestItem convenience initializers and mutators

extension SetMercariSalesDiscardedRequestItem {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(SetMercariSalesDiscardedRequestItem.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        mercariItemId: String? = nil,
        mercariOrderId: String?? = nil,
        priceSoldFor: Double?? = nil,
        title: String?? = nil
    ) -> SetMercariSalesDiscardedRequestItem {
        return SetMercariSalesDiscardedRequestItem(
            mercariItemId: mercariItemId ?? self.mercariItemId,
            mercariOrderId: mercariOrderId ?? self.mercariOrderId,
            priceSoldFor: priceSoldFor ?? self.priceSoldFor,
            title: title ?? self.title
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - SetMercariSalesDiscardedResponse
struct SetMercariSalesDiscardedResponse: Codable, Equatable, Sendable {
    let updated: Int

    enum CodingKeys: String, CodingKey {
        case updated = "updated"
    }
}

// MARK: SetMercariSalesDiscardedResponse convenience initializers and mutators

extension SetMercariSalesDiscardedResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(SetMercariSalesDiscardedResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        updated: Int? = nil
    ) -> SetMercariSalesDiscardedResponse {
        return SetMercariSalesDiscardedResponse(
            updated: updated ?? self.updated
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - StartPostJobRequest
struct StartPostJobRequest: Codable, Equatable, Sendable {
    let platform: GetOrderTakeHomeRequestPlatform
    let productId: String

    enum CodingKeys: String, CodingKey {
        case platform = "platform"
        case productId = "productId"
    }
}

// MARK: StartPostJobRequest convenience initializers and mutators

extension StartPostJobRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(StartPostJobRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        platform: GetOrderTakeHomeRequestPlatform? = nil,
        productId: String? = nil
    ) -> StartPostJobRequest {
        return StartPostJobRequest(
            platform: platform ?? self.platform,
            productId: productId ?? self.productId
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - StartPostJobResponse
struct StartPostJobResponse: Codable, Equatable, Sendable {
    let alreadyRunning: Bool
    let jobId: String

    enum CodingKeys: String, CodingKey {
        case alreadyRunning = "alreadyRunning"
        case jobId = "jobId"
    }
}

// MARK: StartPostJobResponse convenience initializers and mutators

extension StartPostJobResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(StartPostJobResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        alreadyRunning: Bool? = nil,
        jobId: String? = nil
    ) -> StartPostJobResponse {
        return StartPostJobResponse(
            alreadyRunning: alreadyRunning ?? self.alreadyRunning,
            jobId: jobId ?? self.jobId
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - SuggestEtsyCategoryRequest
struct SuggestEtsyCategoryRequest: Codable, Equatable, Sendable {
    let category: String?
    let credentialSet: String?
    let title: String?

    enum CodingKeys: String, CodingKey {
        case category = "category"
        case credentialSet = "credentialSet"
        case title = "title"
    }
}

// MARK: SuggestEtsyCategoryRequest convenience initializers and mutators

extension SuggestEtsyCategoryRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(SuggestEtsyCategoryRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        category: String?? = nil,
        credentialSet: String?? = nil,
        title: String?? = nil
    ) -> SuggestEtsyCategoryRequest {
        return SuggestEtsyCategoryRequest(
            category: category ?? self.category,
            credentialSet: credentialSet ?? self.credentialSet,
            title: title ?? self.title
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - SuggestEtsyCategoryResponse
struct SuggestEtsyCategoryResponse: Codable, Equatable, Sendable {
    let taxonomyId: Double
    let taxonomyName: String

    enum CodingKeys: String, CodingKey {
        case taxonomyId = "taxonomyId"
        case taxonomyName = "taxonomyName"
    }
}

// MARK: SuggestEtsyCategoryResponse convenience initializers and mutators

extension SuggestEtsyCategoryResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(SuggestEtsyCategoryResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        taxonomyId: Double? = nil,
        taxonomyName: String? = nil
    ) -> SuggestEtsyCategoryResponse {
        return SuggestEtsyCategoryResponse(
            taxonomyId: taxonomyId ?? self.taxonomyId,
            taxonomyName: taxonomyName ?? self.taxonomyName
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - SyncPurchaseOrdersResponse
struct SyncPurchaseOrdersResponse: Codable, Equatable, Sendable {
    let failed: Int
    let updated: Int

    enum CodingKeys: String, CodingKey {
        case failed = "failed"
        case updated = "updated"
    }
}

// MARK: SyncPurchaseOrdersResponse convenience initializers and mutators

extension SyncPurchaseOrdersResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(SyncPurchaseOrdersResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        failed: Int? = nil,
        updated: Int? = nil
    ) -> SyncPurchaseOrdersResponse {
        return SyncPurchaseOrdersResponse(
            failed: failed ?? self.failed,
            updated: updated ?? self.updated
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - SyncSalesPlatformError
struct SyncSalesPlatformError: Codable, Equatable, Sendable {
    let message: String
    let platform: String

    enum CodingKeys: String, CodingKey {
        case message = "message"
        case platform = "platform"
    }
}

// MARK: SyncSalesPlatformError convenience initializers and mutators

extension SyncSalesPlatformError {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(SyncSalesPlatformError.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        message: String? = nil,
        platform: String? = nil
    ) -> SyncSalesPlatformError {
        return SyncSalesPlatformError(
            message: message ?? self.message,
            platform: platform ?? self.platform
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - SyncSalesRequest
struct SyncSalesRequest: Codable, Equatable, Sendable {
    let platform: SyncSalesRequestPlatform?
    let since: SoldAtUnion?

    enum CodingKeys: String, CodingKey {
        case platform = "platform"
        case since = "since"
    }
}

// MARK: SyncSalesRequest convenience initializers and mutators

extension SyncSalesRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(SyncSalesRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        platform: SyncSalesRequestPlatform?? = nil,
        since: SoldAtUnion?? = nil
    ) -> SyncSalesRequest {
        return SyncSalesRequest(
            platform: platform ?? self.platform,
            since: since ?? self.since
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

enum SyncSalesRequestPlatform: String, Codable, Equatable, Sendable {
    case ebay = "ebay"
    case etsy = "etsy"
    case tiktok = "tiktok"
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - SyncSalesResponse
struct SyncSalesResponse: Codable, Equatable, Sendable {
    let errors: [SyncSalesPlatformError]
    let imported: Int
    let saleIds: [String]
    let skipped: Int

    enum CodingKeys: String, CodingKey {
        case errors = "errors"
        case imported = "imported"
        case saleIds = "saleIds"
        case skipped = "skipped"
    }
}

// MARK: SyncSalesResponse convenience initializers and mutators

extension SyncSalesResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(SyncSalesResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        errors: [SyncSalesPlatformError]? = nil,
        imported: Int? = nil,
        saleIds: [String]? = nil,
        skipped: Int? = nil
    ) -> SyncSalesResponse {
        return SyncSalesResponse(
            errors: errors ?? self.errors,
            imported: imported ?? self.imported,
            saleIds: saleIds ?? self.saleIds,
            skipped: skipped ?? self.skipped
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - TextToListingsRequest
struct TextToListingsRequest: Codable, Equatable, Sendable {
    let context: String?
    let maxItems: Int?
    let pendingItems: [PendingItem]?
    let text: String?

    enum CodingKeys: String, CodingKey {
        case context = "context"
        case maxItems = "maxItems"
        case pendingItems = "pendingItems"
        case text = "text"
    }
}

// MARK: TextToListingsRequest convenience initializers and mutators

extension TextToListingsRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(TextToListingsRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        context: String?? = nil,
        maxItems: Int?? = nil,
        pendingItems: [PendingItem]?? = nil,
        text: String?? = nil
    ) -> TextToListingsRequest {
        return TextToListingsRequest(
            context: context ?? self.context,
            maxItems: maxItems ?? self.maxItems,
            pendingItems: pendingItems ?? self.pendingItems,
            text: text ?? self.text
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - TextToListingsResponse
struct TextToListingsResponse: Codable, Equatable, Sendable {
    let aiModel: String
    let aiPromptVersion: String
    let context: String
    let drafts: [DraftProposal]
    let links: [TextToListingsResponseLink]?
    let needsDecision: [TextToListingsResponseNeedsDecision]?
    let remaining: [PendingItem]
    let unparsedText: String

    enum CodingKeys: String, CodingKey {
        case aiModel = "aiModel"
        case aiPromptVersion = "aiPromptVersion"
        case context = "context"
        case drafts = "drafts"
        case links = "links"
        case needsDecision = "needsDecision"
        case remaining = "remaining"
        case unparsedText = "unparsedText"
    }
}

// MARK: TextToListingsResponse convenience initializers and mutators

extension TextToListingsResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(TextToListingsResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        aiModel: String? = nil,
        aiPromptVersion: String? = nil,
        context: String? = nil,
        drafts: [DraftProposal]? = nil,
        links: [TextToListingsResponseLink]?? = nil,
        needsDecision: [TextToListingsResponseNeedsDecision]?? = nil,
        remaining: [PendingItem]? = nil,
        unparsedText: String? = nil
    ) -> TextToListingsResponse {
        return TextToListingsResponse(
            aiModel: aiModel ?? self.aiModel,
            aiPromptVersion: aiPromptVersion ?? self.aiPromptVersion,
            context: context ?? self.context,
            drafts: drafts ?? self.drafts,
            links: links ?? self.links,
            needsDecision: needsDecision ?? self.needsDecision,
            remaining: remaining ?? self.remaining,
            unparsedText: unparsedText ?? self.unparsedText
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - TextToListingsResponseLink
struct TextToListingsResponseLink: Codable, Equatable, Sendable {
    let error: String?
    let source: SourceProductSource
    let status: SourceProductStatus
    let title: String?
    let url: String

    enum CodingKeys: String, CodingKey {
        case error = "error"
        case source = "source"
        case status = "status"
        case title = "title"
        case url = "url"
    }
}

// MARK: TextToListingsResponseLink convenience initializers and mutators

extension TextToListingsResponseLink {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(TextToListingsResponseLink.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        error: String?? = nil,
        source: SourceProductSource? = nil,
        status: SourceProductStatus? = nil,
        title: String?? = nil,
        url: String? = nil
    ) -> TextToListingsResponseLink {
        return TextToListingsResponseLink(
            error: error ?? self.error,
            source: source ?? self.source,
            status: status ?? self.status,
            title: title ?? self.title,
            url: url ?? self.url
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - TextToListingsResponseNeedsDecision
struct TextToListingsResponseNeedsDecision: Codable, Equatable, Sendable {
    let asBundle: PendingItem
    let asIndividual: [PendingItem]
    let memberTitles: [String]
    let sourceText: String
    let title: String

    enum CodingKeys: String, CodingKey {
        case asBundle = "asBundle"
        case asIndividual = "asIndividual"
        case memberTitles = "memberTitles"
        case sourceText = "sourceText"
        case title = "title"
    }
}

// MARK: TextToListingsResponseNeedsDecision convenience initializers and mutators

extension TextToListingsResponseNeedsDecision {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(TextToListingsResponseNeedsDecision.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        asBundle: PendingItem? = nil,
        asIndividual: [PendingItem]? = nil,
        memberTitles: [String]? = nil,
        sourceText: String? = nil,
        title: String? = nil
    ) -> TextToListingsResponseNeedsDecision {
        return TextToListingsResponseNeedsDecision(
            asBundle: asBundle ?? self.asBundle,
            asIndividual: asIndividual ?? self.asIndividual,
            memberTitles: memberTitles ?? self.memberTitles,
            sourceText: sourceText ?? self.sourceText,
            title: title ?? self.title
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - TiktokCreateListingRequest
struct TiktokCreateListingRequest: Codable, Equatable, Sendable {
    let categoryId: String?
    let productId: String
    let title: String?

    enum CodingKeys: String, CodingKey {
        case categoryId = "categoryId"
        case productId = "productId"
        case title = "title"
    }
}

// MARK: TiktokCreateListingRequest convenience initializers and mutators

extension TiktokCreateListingRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(TiktokCreateListingRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        categoryId: String?? = nil,
        productId: String? = nil,
        title: String?? = nil
    ) -> TiktokCreateListingRequest {
        return TiktokCreateListingRequest(
            categoryId: categoryId ?? self.categoryId,
            productId: productId ?? self.productId,
            title: title ?? self.title
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - TiktokCreateListingResponse
struct TiktokCreateListingResponse: Codable, Equatable, Sendable {
    let alreadyListed: Bool?
    let categoryId: String?
    let tiktokProductId: String

    enum CodingKeys: String, CodingKey {
        case alreadyListed = "alreadyListed"
        case categoryId = "categoryId"
        case tiktokProductId = "tiktokProductId"
    }
}

// MARK: TiktokCreateListingResponse convenience initializers and mutators

extension TiktokCreateListingResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(TiktokCreateListingResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        alreadyListed: Bool?? = nil,
        categoryId: String?? = nil,
        tiktokProductId: String? = nil
    ) -> TiktokCreateListingResponse {
        return TiktokCreateListingResponse(
            alreadyListed: alreadyListed ?? self.alreadyListed,
            categoryId: categoryId ?? self.categoryId,
            tiktokProductId: tiktokProductId ?? self.tiktokProductId
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - TiktokDeleteListingRequest
struct TiktokDeleteListingRequest: Codable, Equatable, Sendable {
    let productId: String

    enum CodingKeys: String, CodingKey {
        case productId = "productId"
    }
}

// MARK: TiktokDeleteListingRequest convenience initializers and mutators

extension TiktokDeleteListingRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(TiktokDeleteListingRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        productId: String? = nil
    ) -> TiktokDeleteListingRequest {
        return TiktokDeleteListingRequest(
            productId: productId ?? self.productId
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - TiktokDeleteListingResponse
struct TiktokDeleteListingResponse: Codable, Equatable, Sendable {
    let success: Bool

    enum CodingKeys: String, CodingKey {
        case success = "success"
    }
}

// MARK: TiktokDeleteListingResponse convenience initializers and mutators

extension TiktokDeleteListingResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(TiktokDeleteListingResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        success: Bool? = nil
    ) -> TiktokDeleteListingResponse {
        return TiktokDeleteListingResponse(
            success: success ?? self.success
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - TiktokMarkShippedRequest
struct TiktokMarkShippedRequest: Codable, Equatable, Sendable {
    let saleId: String
    let shippingProviderId: String
    let shippingProviderName: String?
    let trackingNumber: String

    enum CodingKeys: String, CodingKey {
        case saleId = "saleId"
        case shippingProviderId = "shippingProviderId"
        case shippingProviderName = "shippingProviderName"
        case trackingNumber = "trackingNumber"
    }
}

// MARK: TiktokMarkShippedRequest convenience initializers and mutators

extension TiktokMarkShippedRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(TiktokMarkShippedRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        saleId: String? = nil,
        shippingProviderId: String? = nil,
        shippingProviderName: String?? = nil,
        trackingNumber: String? = nil
    ) -> TiktokMarkShippedRequest {
        return TiktokMarkShippedRequest(
            saleId: saleId ?? self.saleId,
            shippingProviderId: shippingProviderId ?? self.shippingProviderId,
            shippingProviderName: shippingProviderName ?? self.shippingProviderName,
            trackingNumber: trackingNumber ?? self.trackingNumber
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - TiktokMarkShippedResponse
struct TiktokMarkShippedResponse: Codable, Equatable, Sendable {
    let packageId: String?
    let success: Bool

    enum CodingKeys: String, CodingKey {
        case packageId = "packageId"
        case success = "success"
    }
}

// MARK: TiktokMarkShippedResponse convenience initializers and mutators

extension TiktokMarkShippedResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(TiktokMarkShippedResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        packageId: String?? = nil,
        success: Bool? = nil
    ) -> TiktokMarkShippedResponse {
        return TiktokMarkShippedResponse(
            packageId: packageId ?? self.packageId,
            success: success ?? self.success
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - TiktokShippingProvidersRequest
struct TiktokShippingProvidersRequest: Codable, Equatable, Sendable {
    let saleId: String

    enum CodingKeys: String, CodingKey {
        case saleId = "saleId"
    }
}

// MARK: TiktokShippingProvidersRequest convenience initializers and mutators

extension TiktokShippingProvidersRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(TiktokShippingProvidersRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        saleId: String? = nil
    ) -> TiktokShippingProvidersRequest {
        return TiktokShippingProvidersRequest(
            saleId: saleId ?? self.saleId
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - TiktokShippingProvidersResponse
struct TiktokShippingProvidersResponse: Codable, Equatable, Sendable {
    let providers: [Provider]

    enum CodingKeys: String, CodingKey {
        case providers = "providers"
    }
}

// MARK: TiktokShippingProvidersResponse convenience initializers and mutators

extension TiktokShippingProvidersResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(TiktokShippingProvidersResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        providers: [Provider]? = nil
    ) -> TiktokShippingProvidersResponse {
        return TiktokShippingProvidersResponse(
            providers: providers ?? self.providers
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - Provider
struct Provider: Codable, Equatable, Sendable {
    let id: String
    let name: String

    enum CodingKeys: String, CodingKey {
        case id = "id"
        case name = "name"
    }
}

// MARK: Provider convenience initializers and mutators

extension Provider {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(Provider.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        id: String? = nil,
        name: String? = nil
    ) -> Provider {
        return Provider(
            id: id ?? self.id,
            name: name ?? self.name
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - TiktokSuggestCategoryRequest
struct TiktokSuggestCategoryRequest: Codable, Equatable, Sendable {
    let categoryId: String?
    let productId: String

    enum CodingKeys: String, CodingKey {
        case categoryId = "categoryId"
        case productId = "productId"
    }
}

// MARK: TiktokSuggestCategoryRequest convenience initializers and mutators

extension TiktokSuggestCategoryRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(TiktokSuggestCategoryRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        categoryId: String?? = nil,
        productId: String? = nil
    ) -> TiktokSuggestCategoryRequest {
        return TiktokSuggestCategoryRequest(
            categoryId: categoryId ?? self.categoryId,
            productId: productId ?? self.productId
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - TiktokSuggestCategoryResponse
struct TiktokSuggestCategoryResponse: Codable, Equatable, Sendable {
    let categoryId: String
    let filledAttributes: Int
    let missing: [String]
    let path: String?
    let problem: String?
    let recommended: Bool
    let unmet: [String]

    enum CodingKeys: String, CodingKey {
        case categoryId = "categoryId"
        case filledAttributes = "filledAttributes"
        case missing = "missing"
        case path = "path"
        case problem = "problem"
        case recommended = "recommended"
        case unmet = "unmet"
    }
}

// MARK: TiktokSuggestCategoryResponse convenience initializers and mutators

extension TiktokSuggestCategoryResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(TiktokSuggestCategoryResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        categoryId: String? = nil,
        filledAttributes: Int? = nil,
        missing: [String]? = nil,
        path: String?? = nil,
        problem: String?? = nil,
        recommended: Bool? = nil,
        unmet: [String]? = nil
    ) -> TiktokSuggestCategoryResponse {
        return TiktokSuggestCategoryResponse(
            categoryId: categoryId ?? self.categoryId,
            filledAttributes: filledAttributes ?? self.filledAttributes,
            missing: missing ?? self.missing,
            path: path ?? self.path,
            problem: problem ?? self.problem,
            recommended: recommended ?? self.recommended,
            unmet: unmet ?? self.unmet
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - UndoMercariAutoImportRequest
struct UndoMercariAutoImportRequest: Codable, Equatable, Sendable {
    let items: [UndoMercariAutoImportRequestItem]

    enum CodingKeys: String, CodingKey {
        case items = "items"
    }
}

// MARK: UndoMercariAutoImportRequest convenience initializers and mutators

extension UndoMercariAutoImportRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(UndoMercariAutoImportRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        items: [UndoMercariAutoImportRequestItem]? = nil
    ) -> UndoMercariAutoImportRequest {
        return UndoMercariAutoImportRequest(
            items: items ?? self.items
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - UndoMercariAutoImportRequestItem
struct UndoMercariAutoImportRequestItem: Codable, Equatable, Sendable {
    let mercariItemId: String
    let mercariOrderId: String?

    enum CodingKeys: String, CodingKey {
        case mercariItemId = "mercariItemId"
        case mercariOrderId = "mercariOrderId"
    }
}

// MARK: UndoMercariAutoImportRequestItem convenience initializers and mutators

extension UndoMercariAutoImportRequestItem {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(UndoMercariAutoImportRequestItem.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        mercariItemId: String? = nil,
        mercariOrderId: String?? = nil
    ) -> UndoMercariAutoImportRequestItem {
        return UndoMercariAutoImportRequestItem(
            mercariItemId: mercariItemId ?? self.mercariItemId,
            mercariOrderId: mercariOrderId ?? self.mercariOrderId
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - UndoMercariAutoImportResponse
struct UndoMercariAutoImportResponse: Codable, Equatable, Sendable {
    let inbox: UndoMercariAutoImportResponseInbox
    let undone: Int

    enum CodingKeys: String, CodingKey {
        case inbox = "inbox"
        case undone = "undone"
    }
}

// MARK: UndoMercariAutoImportResponse convenience initializers and mutators

extension UndoMercariAutoImportResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(UndoMercariAutoImportResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        inbox: UndoMercariAutoImportResponseInbox? = nil,
        undone: Int? = nil
    ) -> UndoMercariAutoImportResponse {
        return UndoMercariAutoImportResponse(
            inbox: inbox ?? self.inbox,
            undone: undone ?? self.undone
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - UndoMercariAutoImportResponseInbox
struct UndoMercariAutoImportResponseInbox: Codable, Equatable, Sendable {
    let discarded: [FluffyDiscarded]
    let pending: [FluffyPending]

    enum CodingKeys: String, CodingKey {
        case discarded = "discarded"
        case pending = "pending"
    }
}

// MARK: UndoMercariAutoImportResponseInbox convenience initializers and mutators

extension UndoMercariAutoImportResponseInbox {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(UndoMercariAutoImportResponseInbox.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        discarded: [FluffyDiscarded]? = nil,
        pending: [FluffyPending]? = nil
    ) -> UndoMercariAutoImportResponseInbox {
        return UndoMercariAutoImportResponseInbox(
            discarded: discarded ?? self.discarded,
            pending: pending ?? self.pending
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - FluffyDiscarded
struct FluffyDiscarded: Codable, Equatable, Sendable {
    let inboxState: InboxState
    let item: IndigoItem
    let missing: [Missing]
    let productId: String?
    let productTitle: String?
    let suggestedProductId: String?
    let suggestedProductTitle: String?
    let variantSku: String?

    enum CodingKeys: String, CodingKey {
        case inboxState = "inboxState"
        case item = "item"
        case missing = "missing"
        case productId = "productId"
        case productTitle = "productTitle"
        case suggestedProductId = "suggestedProductId"
        case suggestedProductTitle = "suggestedProductTitle"
        case variantSku = "variantSku"
    }
}

// MARK: FluffyDiscarded convenience initializers and mutators

extension FluffyDiscarded {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(FluffyDiscarded.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        inboxState: InboxState? = nil,
        item: IndigoItem? = nil,
        missing: [Missing]? = nil,
        productId: String?? = nil,
        productTitle: String?? = nil,
        suggestedProductId: String?? = nil,
        suggestedProductTitle: String?? = nil,
        variantSku: String?? = nil
    ) -> FluffyDiscarded {
        return FluffyDiscarded(
            inboxState: inboxState ?? self.inboxState,
            item: item ?? self.item,
            missing: missing ?? self.missing,
            productId: productId ?? self.productId,
            productTitle: productTitle ?? self.productTitle,
            suggestedProductId: suggestedProductId ?? self.suggestedProductId,
            suggestedProductTitle: suggestedProductTitle ?? self.suggestedProductTitle,
            variantSku: variantSku ?? self.variantSku
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - IndigoItem
struct IndigoItem: Codable, Equatable, Sendable {
    let buyerName: String?
    let mercariItemId: String
    let mercariOrderId: String?
    let priceSoldFor: Double?
    let quantity: Int?
    let shippingRevenue: Double?
    let soldAt: SoldAtUnion?
    let soldDate: String?
    let soldDateText: String?
    let status: ItemStatus?
    let takeHome: Double?
    let thumbnailUrl: String?
    let title: String?
    let trackingNumber: String?

    enum CodingKeys: String, CodingKey {
        case buyerName = "buyerName"
        case mercariItemId = "mercariItemId"
        case mercariOrderId = "mercariOrderId"
        case priceSoldFor = "priceSoldFor"
        case quantity = "quantity"
        case shippingRevenue = "shippingRevenue"
        case soldAt = "soldAt"
        case soldDate = "soldDate"
        case soldDateText = "soldDateText"
        case status = "status"
        case takeHome = "takeHome"
        case thumbnailUrl = "thumbnailUrl"
        case title = "title"
        case trackingNumber = "trackingNumber"
    }
}

// MARK: IndigoItem convenience initializers and mutators

extension IndigoItem {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(IndigoItem.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        buyerName: String?? = nil,
        mercariItemId: String? = nil,
        mercariOrderId: String?? = nil,
        priceSoldFor: Double?? = nil,
        quantity: Int?? = nil,
        shippingRevenue: Double?? = nil,
        soldAt: SoldAtUnion?? = nil,
        soldDate: String?? = nil,
        soldDateText: String?? = nil,
        status: ItemStatus?? = nil,
        takeHome: Double?? = nil,
        thumbnailUrl: String?? = nil,
        title: String?? = nil,
        trackingNumber: String?? = nil
    ) -> IndigoItem {
        return IndigoItem(
            buyerName: buyerName ?? self.buyerName,
            mercariItemId: mercariItemId ?? self.mercariItemId,
            mercariOrderId: mercariOrderId ?? self.mercariOrderId,
            priceSoldFor: priceSoldFor ?? self.priceSoldFor,
            quantity: quantity ?? self.quantity,
            shippingRevenue: shippingRevenue ?? self.shippingRevenue,
            soldAt: soldAt ?? self.soldAt,
            soldDate: soldDate ?? self.soldDate,
            soldDateText: soldDateText ?? self.soldDateText,
            status: status ?? self.status,
            takeHome: takeHome ?? self.takeHome,
            thumbnailUrl: thumbnailUrl ?? self.thumbnailUrl,
            title: title ?? self.title,
            trackingNumber: trackingNumber ?? self.trackingNumber
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - FluffyPending
struct FluffyPending: Codable, Equatable, Sendable {
    let inboxState: InboxState
    let item: IndecentItem
    let missing: [Missing]
    let productId: String?
    let productTitle: String?
    let suggestedProductId: String?
    let suggestedProductTitle: String?
    let variantSku: String?

    enum CodingKeys: String, CodingKey {
        case inboxState = "inboxState"
        case item = "item"
        case missing = "missing"
        case productId = "productId"
        case productTitle = "productTitle"
        case suggestedProductId = "suggestedProductId"
        case suggestedProductTitle = "suggestedProductTitle"
        case variantSku = "variantSku"
    }
}

// MARK: FluffyPending convenience initializers and mutators

extension FluffyPending {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(FluffyPending.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        inboxState: InboxState? = nil,
        item: IndecentItem? = nil,
        missing: [Missing]? = nil,
        productId: String?? = nil,
        productTitle: String?? = nil,
        suggestedProductId: String?? = nil,
        suggestedProductTitle: String?? = nil,
        variantSku: String?? = nil
    ) -> FluffyPending {
        return FluffyPending(
            inboxState: inboxState ?? self.inboxState,
            item: item ?? self.item,
            missing: missing ?? self.missing,
            productId: productId ?? self.productId,
            productTitle: productTitle ?? self.productTitle,
            suggestedProductId: suggestedProductId ?? self.suggestedProductId,
            suggestedProductTitle: suggestedProductTitle ?? self.suggestedProductTitle,
            variantSku: variantSku ?? self.variantSku
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - IndecentItem
struct IndecentItem: Codable, Equatable, Sendable {
    let buyerName: String?
    let mercariItemId: String
    let mercariOrderId: String?
    let priceSoldFor: Double?
    let quantity: Int?
    let shippingRevenue: Double?
    let soldAt: SoldAtUnion?
    let soldDate: String?
    let soldDateText: String?
    let status: ItemStatus?
    let takeHome: Double?
    let thumbnailUrl: String?
    let title: String?
    let trackingNumber: String?

    enum CodingKeys: String, CodingKey {
        case buyerName = "buyerName"
        case mercariItemId = "mercariItemId"
        case mercariOrderId = "mercariOrderId"
        case priceSoldFor = "priceSoldFor"
        case quantity = "quantity"
        case shippingRevenue = "shippingRevenue"
        case soldAt = "soldAt"
        case soldDate = "soldDate"
        case soldDateText = "soldDateText"
        case status = "status"
        case takeHome = "takeHome"
        case thumbnailUrl = "thumbnailUrl"
        case title = "title"
        case trackingNumber = "trackingNumber"
    }
}

// MARK: IndecentItem convenience initializers and mutators

extension IndecentItem {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(IndecentItem.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        buyerName: String?? = nil,
        mercariItemId: String? = nil,
        mercariOrderId: String?? = nil,
        priceSoldFor: Double?? = nil,
        quantity: Int?? = nil,
        shippingRevenue: Double?? = nil,
        soldAt: SoldAtUnion?? = nil,
        soldDate: String?? = nil,
        soldDateText: String?? = nil,
        status: ItemStatus?? = nil,
        takeHome: Double?? = nil,
        thumbnailUrl: String?? = nil,
        title: String?? = nil,
        trackingNumber: String?? = nil
    ) -> IndecentItem {
        return IndecentItem(
            buyerName: buyerName ?? self.buyerName,
            mercariItemId: mercariItemId ?? self.mercariItemId,
            mercariOrderId: mercariOrderId ?? self.mercariOrderId,
            priceSoldFor: priceSoldFor ?? self.priceSoldFor,
            quantity: quantity ?? self.quantity,
            shippingRevenue: shippingRevenue ?? self.shippingRevenue,
            soldAt: soldAt ?? self.soldAt,
            soldDate: soldDate ?? self.soldDate,
            soldDateText: soldDateText ?? self.soldDateText,
            status: status ?? self.status,
            takeHome: takeHome ?? self.takeHome,
            thumbnailUrl: thumbnailUrl ?? self.thumbnailUrl,
            title: title ?? self.title,
            trackingNumber: trackingNumber ?? self.trackingNumber
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - UpdateMercariListingStatusRequest
struct UpdateMercariListingStatusRequest: Codable, Equatable, Sendable {
    let category: String?
    let error: String?
    let listingId: String?
    let productId: String
    let status: UpdateMercariListingStatusRequestStatus
    let syncedDescription: String?
    let syncedImages: [String]?
    let syncedPrice: Double?
    let syncedTitle: String?
    let url: String?
    let variantId: String?

    enum CodingKeys: String, CodingKey {
        case category = "category"
        case error = "error"
        case listingId = "listingId"
        case productId = "productId"
        case status = "status"
        case syncedDescription = "syncedDescription"
        case syncedImages = "syncedImages"
        case syncedPrice = "syncedPrice"
        case syncedTitle = "syncedTitle"
        case url = "url"
        case variantId = "variantId"
    }
}

// MARK: UpdateMercariListingStatusRequest convenience initializers and mutators

extension UpdateMercariListingStatusRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(UpdateMercariListingStatusRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        category: String?? = nil,
        error: String?? = nil,
        listingId: String?? = nil,
        productId: String? = nil,
        status: UpdateMercariListingStatusRequestStatus? = nil,
        syncedDescription: String?? = nil,
        syncedImages: [String]?? = nil,
        syncedPrice: Double?? = nil,
        syncedTitle: String?? = nil,
        url: String?? = nil,
        variantId: String?? = nil
    ) -> UpdateMercariListingStatusRequest {
        return UpdateMercariListingStatusRequest(
            category: category ?? self.category,
            error: error ?? self.error,
            listingId: listingId ?? self.listingId,
            productId: productId ?? self.productId,
            status: status ?? self.status,
            syncedDescription: syncedDescription ?? self.syncedDescription,
            syncedImages: syncedImages ?? self.syncedImages,
            syncedPrice: syncedPrice ?? self.syncedPrice,
            syncedTitle: syncedTitle ?? self.syncedTitle,
            url: url ?? self.url,
            variantId: variantId ?? self.variantId
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

enum UpdateMercariListingStatusRequestStatus: String, Codable, Equatable, Sendable {
    case active = "active"
    case draft = "draft"
    case error = "error"
    case inactive = "inactive"
    case sold = "sold"
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - UpdateMercariListingStatusResponse
struct UpdateMercariListingStatusResponse: Codable, Equatable, Sendable {
    let ok: Bool

    enum CodingKeys: String, CodingKey {
        case ok = "ok"
    }
}

// MARK: UpdateMercariListingStatusResponse convenience initializers and mutators

extension UpdateMercariListingStatusResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(UpdateMercariListingStatusResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        ok: Bool? = nil
    ) -> UpdateMercariListingStatusResponse {
        return UpdateMercariListingStatusResponse(
            ok: ok ?? self.ok
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - UpdateSaleStagesRequest
struct UpdateSaleStagesRequest: Codable, Equatable, Sendable {
    let stages: [Stage]

    enum CodingKeys: String, CodingKey {
        case stages = "stages"
    }
}

// MARK: UpdateSaleStagesRequest convenience initializers and mutators

extension UpdateSaleStagesRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(UpdateSaleStagesRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        stages: [Stage]? = nil
    ) -> UpdateSaleStagesRequest {
        return UpdateSaleStagesRequest(
            stages: stages ?? self.stages
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - Stage
struct Stage: Codable, Equatable, Sendable {
    let builtIn: Bool?
    let key: String
    let label: String

    enum CodingKeys: String, CodingKey {
        case builtIn = "builtIn"
        case key = "key"
        case label = "label"
    }
}

// MARK: Stage convenience initializers and mutators

extension Stage {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(Stage.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        builtIn: Bool?? = nil,
        key: String? = nil,
        label: String? = nil
    ) -> Stage {
        return Stage(
            builtIn: builtIn ?? self.builtIn,
            key: key ?? self.key,
            label: label ?? self.label
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - UpdateSaleStagesResponse
struct UpdateSaleStagesResponse: Codable, Equatable, Sendable {
    let ok: Bool

    enum CodingKeys: String, CodingKey {
        case ok = "ok"
    }
}

// MARK: UpdateSaleStagesResponse convenience initializers and mutators

extension UpdateSaleStagesResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(UpdateSaleStagesResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        ok: Bool? = nil
    ) -> UpdateSaleStagesResponse {
        return UpdateSaleStagesResponse(
            ok: ok ?? self.ok
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - UpdateSaleStatusRequest
struct UpdateSaleStatusRequest: Codable, Equatable, Sendable {
    let saleId: String
    let status: String

    enum CodingKeys: String, CodingKey {
        case saleId = "saleId"
        case status = "status"
    }
}

// MARK: UpdateSaleStatusRequest convenience initializers and mutators

extension UpdateSaleStatusRequest {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(UpdateSaleStatusRequest.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        saleId: String? = nil,
        status: String? = nil
    ) -> UpdateSaleStatusRequest {
        return UpdateSaleStatusRequest(
            saleId: saleId ?? self.saleId,
            status: status ?? self.status
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - UpdateSaleStatusResponse
struct UpdateSaleStatusResponse: Codable, Equatable, Sendable {
    let success: Bool

    enum CodingKeys: String, CodingKey {
        case success = "success"
    }
}

// MARK: UpdateSaleStatusResponse convenience initializers and mutators

extension UpdateSaleStatusResponse {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(UpdateSaleStatusResponse.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        success: Bool? = nil
    ) -> UpdateSaleStatusResponse {
        return UpdateSaleStatusResponse(
            success: success ?? self.success
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - VariantClass
struct VariantClass: Codable, Equatable, Sendable {
    let active: Bool
    let crossPostListingIds: VariantCrossPostListingIdsClass
    let crossPostStatus: VariantCrossPostStatusClass
    let id: String
    let mercariUrl: String?
    let optionValues: [String: String]
    let pendingMercariDeactivation: Bool?
    let pendingMercariRelist: Bool?
    let price: Double?
    let quantity: Int
    let sku: String?
    let sourcePrice: Double?
    let sourceVariantId: String?

    enum CodingKeys: String, CodingKey {
        case active = "active"
        case crossPostListingIds = "crossPostListingIds"
        case crossPostStatus = "crossPostStatus"
        case id = "id"
        case mercariUrl = "mercariUrl"
        case optionValues = "optionValues"
        case pendingMercariDeactivation = "pendingMercariDeactivation"
        case pendingMercariRelist = "pendingMercariRelist"
        case price = "price"
        case quantity = "quantity"
        case sku = "sku"
        case sourcePrice = "sourcePrice"
        case sourceVariantId = "sourceVariantId"
    }
}

// MARK: VariantClass convenience initializers and mutators

extension VariantClass {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(VariantClass.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        active: Bool? = nil,
        crossPostListingIds: VariantCrossPostListingIdsClass? = nil,
        crossPostStatus: VariantCrossPostStatusClass? = nil,
        id: String? = nil,
        mercariUrl: String?? = nil,
        optionValues: [String: String]? = nil,
        pendingMercariDeactivation: Bool?? = nil,
        pendingMercariRelist: Bool?? = nil,
        price: Double?? = nil,
        quantity: Int? = nil,
        sku: String?? = nil,
        sourcePrice: Double?? = nil,
        sourceVariantId: String?? = nil
    ) -> VariantClass {
        return VariantClass(
            active: active ?? self.active,
            crossPostListingIds: crossPostListingIds ?? self.crossPostListingIds,
            crossPostStatus: crossPostStatus ?? self.crossPostStatus,
            id: id ?? self.id,
            mercariUrl: mercariUrl ?? self.mercariUrl,
            optionValues: optionValues ?? self.optionValues,
            pendingMercariDeactivation: pendingMercariDeactivation ?? self.pendingMercariDeactivation,
            pendingMercariRelist: pendingMercariRelist ?? self.pendingMercariRelist,
            price: price ?? self.price,
            quantity: quantity ?? self.quantity,
            sku: sku ?? self.sku,
            sourcePrice: sourcePrice ?? self.sourcePrice,
            sourceVariantId: sourceVariantId ?? self.sourceVariantId
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - VariantCrossPostListingIdsClass
struct VariantCrossPostListingIdsClass: Codable, Equatable, Sendable {
    let ebay: String?
    let etsy: String?
    let mercari: String?
    let tiktok: String?

    enum CodingKeys: String, CodingKey {
        case ebay = "ebay"
        case etsy = "etsy"
        case mercari = "mercari"
        case tiktok = "tiktok"
    }
}

// MARK: VariantCrossPostListingIdsClass convenience initializers and mutators

extension VariantCrossPostListingIdsClass {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(VariantCrossPostListingIdsClass.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        ebay: String?? = nil,
        etsy: String?? = nil,
        mercari: String?? = nil,
        tiktok: String?? = nil
    ) -> VariantCrossPostListingIdsClass {
        return VariantCrossPostListingIdsClass(
            ebay: ebay ?? self.ebay,
            etsy: etsy ?? self.etsy,
            mercari: mercari ?? self.mercari,
            tiktok: tiktok ?? self.tiktok
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

//
// Hashable or Equatable:
// The compiler will not be able to synthesize the implementation of Hashable or Equatable
// for types that require the use of JSONAny, nor will the implementation of Hashable be
// synthesized for types that have collections (such as arrays or dictionaries).

// MARK: - VariantCrossPostStatusClass
struct VariantCrossPostStatusClass: Codable, Equatable, Sendable {
    let ebay: String?
    let etsy: String?
    let mercari: String?
    let tiktok: String?

    enum CodingKeys: String, CodingKey {
        case ebay = "ebay"
        case etsy = "etsy"
        case mercari = "mercari"
        case tiktok = "tiktok"
    }
}

// MARK: VariantCrossPostStatusClass convenience initializers and mutators

extension VariantCrossPostStatusClass {
    init(data: Data) throws {
        self = try newJSONDecoder().decode(VariantCrossPostStatusClass.self, from: data)
    }

    init(_ json: String, using encoding: String.Encoding = .utf8) throws {
        guard let data = json.data(using: encoding) else {
            throw NSError(domain: "JSONDecoding", code: 0, userInfo: nil)
        }
        try self.init(data: data)
    }

    init(fromURL url: URL) throws {
        try self.init(data: try Data(contentsOf: url))
    }

    func with(
        ebay: String?? = nil,
        etsy: String?? = nil,
        mercari: String?? = nil,
        tiktok: String?? = nil
    ) -> VariantCrossPostStatusClass {
        return VariantCrossPostStatusClass(
            ebay: ebay ?? self.ebay,
            etsy: etsy ?? self.etsy,
            mercari: mercari ?? self.mercari,
            tiktok: tiktok ?? self.tiktok
        )
    }

    func jsonData() throws -> Data {
        return try newJSONEncoder().encode(self)
    }

    func jsonString(encoding: String.Encoding = .utf8) throws -> String? {
        return String(data: try self.jsonData(), encoding: encoding)
    }
}

// MARK: - Helper functions for creating encoders and decoders

func newJSONDecoder() -> JSONDecoder {
    let decoder = JSONDecoder()
    if #available(iOS 10.0, OSX 10.12, tvOS 10.0, watchOS 3.0, *) {
        decoder.dateDecodingStrategy = .iso8601
    }
    return decoder
}

func newJSONEncoder() -> JSONEncoder {
    let encoder = JSONEncoder()
    if #available(iOS 10.0, OSX 10.12, tvOS 10.0, watchOS 3.0, *) {
        encoder.dateEncodingStrategy = .iso8601
    }
    return encoder
}

// MARK: - Encode/decode helpers

class JSONNull: Codable, Hashable {

    public static func == (lhs: JSONNull, rhs: JSONNull) -> Bool {
        return true
    }

    public var hashValue: Int {
        return 0
    }

    public func hash(into hasher: inout Hasher) {
        // No-op
    }

    public init() {}

    public required init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if !container.decodeNil() {
            throw DecodingError.typeMismatch(JSONNull.self, DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Wrong type for JSONNull"))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encodeNil()
    }
}

class JSONCodingKey: CodingKey {
    let key: String

    required init?(intValue: Int) {
        return nil
    }

    required init?(stringValue: String) {
        key = stringValue
    }

    var intValue: Int? {
        return nil
    }

    var stringValue: String {
        return key
    }
}

class JSONAny: Codable {

    let value: Any

    static func decodingError(forCodingPath codingPath: [CodingKey]) -> DecodingError {
        let context = DecodingError.Context(codingPath: codingPath, debugDescription: "Cannot decode JSONAny")
        return DecodingError.typeMismatch(JSONAny.self, context)
    }

    static func encodingError(forValue value: Any, codingPath: [CodingKey]) -> EncodingError {
        let context = EncodingError.Context(codingPath: codingPath, debugDescription: "Cannot encode JSONAny")
        return EncodingError.invalidValue(value, context)
    }

    static func decode(from container: SingleValueDecodingContainer) throws -> Any {
        if let value = try? container.decode(Bool.self) {
            return value
        }
        if let value = try? container.decode(Int64.self) {
            return value
        }
        if let value = try? container.decode(Double.self) {
            return value
        }
        if let value = try? container.decode(String.self) {
            return value
        }
        if container.decodeNil() {
            return JSONNull()
        }
        throw decodingError(forCodingPath: container.codingPath)
    }

    static func decode(from container: inout UnkeyedDecodingContainer) throws -> Any {
        if let value = try? container.decode(Bool.self) {
            return value
        }
        if let value = try? container.decode(Int64.self) {
            return value
        }
        if let value = try? container.decode(Double.self) {
            return value
        }
        if let value = try? container.decode(String.self) {
            return value
        }
        if let value = try? container.decodeNil() {
            if value {
                return JSONNull()
            }
        }
        if var container = try? container.nestedUnkeyedContainer() {
            return try decodeArray(from: &container)
        }
        if var container = try? container.nestedContainer(keyedBy: JSONCodingKey.self) {
            return try decodeDictionary(from: &container)
        }
        throw decodingError(forCodingPath: container.codingPath)
    }

    static func decode(from container: inout KeyedDecodingContainer<JSONCodingKey>, forKey key: JSONCodingKey) throws -> Any {
        if let value = try? container.decode(Bool.self, forKey: key) {
            return value
        }
        if let value = try? container.decode(Int64.self, forKey: key) {
            return value
        }
        if let value = try? container.decode(Double.self, forKey: key) {
            return value
        }
        if let value = try? container.decode(String.self, forKey: key) {
            return value
        }
        if let value = try? container.decodeNil(forKey: key) {
            if value {
                return JSONNull()
            }
        }
        if var container = try? container.nestedUnkeyedContainer(forKey: key) {
            return try decodeArray(from: &container)
        }
        if var container = try? container.nestedContainer(keyedBy: JSONCodingKey.self, forKey: key) {
            return try decodeDictionary(from: &container)
        }
        throw decodingError(forCodingPath: container.codingPath)
    }

    static func decodeArray(from container: inout UnkeyedDecodingContainer) throws -> [Any] {
        var arr: [Any] = []
        while !container.isAtEnd {
            let value = try decode(from: &container)
            arr.append(value)
        }
        return arr
    }

    static func decodeDictionary(from container: inout KeyedDecodingContainer<JSONCodingKey>) throws -> [String: Any] {
        var dict = [String: Any]()
        for key in container.allKeys {
            let value = try decode(from: &container, forKey: key)
            dict[key.stringValue] = value
        }
        return dict
    }

    static func encode(to container: inout UnkeyedEncodingContainer, array: [Any]) throws {
        for value in array {
            if let value = value as? Bool {
                try container.encode(value)
            } else if let value = value as? Int64 {
                try container.encode(value)
            } else if let value = value as? Double {
                try container.encode(value)
            } else if let value = value as? String {
                try container.encode(value)
            } else if value is JSONNull {
                try container.encodeNil()
            } else if let value = value as? [Any] {
                var container = container.nestedUnkeyedContainer()
                try encode(to: &container, array: value)
            } else if let value = value as? [String: Any] {
                var container = container.nestedContainer(keyedBy: JSONCodingKey.self)
                try encode(to: &container, dictionary: value)
            } else {
                throw encodingError(forValue: value, codingPath: container.codingPath)
            }
        }
    }

    static func encode(to container: inout KeyedEncodingContainer<JSONCodingKey>, dictionary: [String: Any]) throws {
        for (key, value) in dictionary {
            let key = JSONCodingKey(stringValue: key)!
            if let value = value as? Bool {
                try container.encode(value, forKey: key)
            } else if let value = value as? Int64 {
                try container.encode(value, forKey: key)
            } else if let value = value as? Double {
                try container.encode(value, forKey: key)
            } else if let value = value as? String {
                try container.encode(value, forKey: key)
            } else if value is JSONNull {
                try container.encodeNil(forKey: key)
            } else if let value = value as? [Any] {
                var container = container.nestedUnkeyedContainer(forKey: key)
                try encode(to: &container, array: value)
            } else if let value = value as? [String: Any] {
                var container = container.nestedContainer(keyedBy: JSONCodingKey.self, forKey: key)
                try encode(to: &container, dictionary: value)
            } else {
                throw encodingError(forValue: value, codingPath: container.codingPath)
            }
        }
    }

    static func encode(to container: inout SingleValueEncodingContainer, value: Any) throws {
        if let value = value as? Bool {
            try container.encode(value)
        } else if let value = value as? Int64 {
            try container.encode(value)
        } else if let value = value as? Double {
            try container.encode(value)
        } else if let value = value as? String {
            try container.encode(value)
        } else if value is JSONNull {
            try container.encodeNil()
        } else {
            throw encodingError(forValue: value, codingPath: container.codingPath)
        }
    }

    public required init(from decoder: Decoder) throws {
        if var arrayContainer = try? decoder.unkeyedContainer() {
            self.value = try JSONAny.decodeArray(from: &arrayContainer)
        } else if var container = try? decoder.container(keyedBy: JSONCodingKey.self) {
            self.value = try JSONAny.decodeDictionary(from: &container)
        } else {
            let container = try decoder.singleValueContainer()
            self.value = try JSONAny.decode(from: container)
        }
    }

    public func encode(to encoder: Encoder) throws {
        if let arr = self.value as? [Any] {
            var container = encoder.unkeyedContainer()
            try JSONAny.encode(to: &container, array: arr)
        } else if let dict = self.value as? [String: Any] {
            var container = encoder.container(keyedBy: JSONCodingKey.self)
            try JSONAny.encode(to: &container, dictionary: dict)
        } else {
            var container = encoder.singleValueContainer()
            try JSONAny.encode(to: &container, value: self.value)
        }
    }
}
