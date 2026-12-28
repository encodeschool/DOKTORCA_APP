self.addEventListener("push", (event) => {
  if (!event.data) return;
  const clientsPromise = self.clients.matchAll({ type: "window", includeUncontrolled: true });
  event.waitUntil(clientsPromise.then((clients) => {
    if (clients.some((client) => client.visibilityState === "visible")) return;
    let payload;
    try {
      payload = event.data.json();
    } catch {
      payload = { notification: { body: event.data.text() } };
    }
    const details = payload.notification || payload.data || {};
    const title = details.title || "Salomat";
    return self.registration.showNotification(title, {
      body: details.body || "",
      icon: "/salomat-mark.png",
      badge: "/salomat-mark.png",
      vibrate: [140, 70, 140],
      data: { route: details.route || "/notifications" },
    });
  }));
});

self.addEventListener("notificationclick", (event) => {
  event.notification.close();
  const route = event.notification.data?.route || "/notifications";
  event.waitUntil(self.clients.matchAll({ type: "window", includeUncontrolled: true }).then((clients) => {
    const existing = clients.find((client) => "focus" in client);
    if (existing) {
      if ("navigate" in existing) existing.navigate(route);
      return existing.focus();
    }
    return self.clients.openWindow(route);
  }));
});
