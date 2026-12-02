import IdentityLookup
import FilterCore

/// iOS, rehberde olmayan bir numaradan SMS geldiğinde bu sınıfı çağırır.
/// Her şey telefonda çalışır; mesaj hiçbir yere gönderilmez.
final class MessageFilterExtension: ILMessageFilterExtension {}

extension MessageFilterExtension: ILMessageFilterQueryHandling, ILMessageFilterCapabilitiesQueryHandling {
    func handle(
        _ queryRequest: ILMessageFilterQueryRequest,
        context: ILMessageFilterExtensionContext,
        completion: @escaping (ILMessageFilterQueryResponse) -> Void
    ) {
        let response = ILMessageFilterQueryResponse()
        let (action, subAction) = Self.decide(body: queryRequest.messageBody, sender: queryRequest.sender)
        response.action = action
        response.subAction = subAction
        completion(response)
    }

    /// Mesajlar'daki filtre listesinde hangi alt klasörlerin görüneceğini iOS'a söyler.
    func handle(
        _ capabilitiesQueryRequest: ILMessageFilterCapabilitiesQueryRequest,
        context: ILMessageFilterExtensionContext,
        completion: @escaping (ILMessageFilterCapabilitiesQueryResponse) -> Void
    ) {
        let response = ILMessageFilterCapabilitiesQueryResponse()
        response.transactionalSubActions = TransactionKind.allCases.map(\.subAction)
        response.promotionalSubActions = [.promotionalOthers]
        completion(response)
    }

    static func decide(body: String?, sender: String?) -> (ILMessageFilterAction, ILMessageFilterSubAction) {
        guard let body, !body.isEmpty else { return (.none, .none) }
        // Kullanıcı kelimelerindeki değişiklikler hemen yansısın diye her mesajda yeniden kurulur (çok hızlı).
        guard let router = try? MessageRouter(store: RuleStore()) else { return (.none, .none) }
        // .junk: "İstenmeyen" klasörüne gider, silinmez. .none: mesaj normal gelir.
        switch router.route(body, sender: sender).0 {
        case .junk: return (.junk, .none)
        case .inbox: return (.none, .none)
        case .promotions: return (.promotion, .promotionalOthers)
        case .transactions(let kind): return (.transaction, kind.subAction)
        }
    }
}

private extension TransactionKind {
    var subAction: ILMessageFilterSubAction {
        switch self {
        case .orders: return .transactionalOrders
        case .finance: return .transactionalFinance
        case .reminders: return .transactionalReminders
        case .health: return .transactionalHealth
        case .publicServices: return .transactionalPublicServices
        case .carrier: return .transactionalCarrier
        case .others: return .transactionalOthers
        }
    }
}
