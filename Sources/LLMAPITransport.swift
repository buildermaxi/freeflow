import Foundation

// A redirect can replay a POST with the recording or transcript on another host.
private final class NoRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping @Sendable (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }
}

enum LLMAPITransport {
    private static func makeSession(for request: URLRequest) throws -> URLSession {
        guard let url = request.url, url.scheme == "https", url.host == "api.openai.com",
              url.port == nil, url.user == nil, url.password == nil else {
            throw URLError(.unsupportedURL)
        }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.urlCache = nil
        configuration.httpShouldSetCookies = false
        let timeout = request.timeoutInterval
        if timeout.isFinite, timeout > 0 {
            configuration.timeoutIntervalForRequest = timeout
            configuration.timeoutIntervalForResource = timeout
        }
        return URLSession(configuration: configuration, delegate: NoRedirects(), delegateQueue: nil)
    }

    static func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        let session = try makeSession(for: request)
        defer { session.finishTasksAndInvalidate() }
        return try await session.data(for: request)
    }

    static func upload(for request: URLRequest, from body: Data) async throws -> (Data, URLResponse) {
        let session = try makeSession(for: request)
        defer { session.finishTasksAndInvalidate() }
        return try await session.upload(for: request, from: body)
    }
}
