/*
 * Copyright (C) 2020-2026 Linagora
 *
 * This program is free software: you can redistribute it and/or modify it under the terms of the GNU Affero General
 * Public License as published by the Free Software Foundation, either version 3 of the License, or (at your option)
 * any later version, provided you comply with the Additional Terms applicable for LinID Identity Manager software by
 * LINAGORA pursuant to Section 7 of the GNU Affero General Public License, subsections (b), (c), and (e), pursuant to
 * which these Appropriate Legal Notices must notably (i) retain the display of the "LinID™" trademark/logo at the top
 * of the interface window, the display of the “You are using the Open Source and free version of LinID™, powered by
 * Linagora © 2009–2013. Contribute to LinID R&D by subscribing to an Enterprise offer!” infobox and in the e-mails
 * sent with the Program, notice appended to any type of outbound messages (e.g. e-mail and meeting requests) as well
 * as in the LinID Identity Manager user interface, (ii) retain all hypertext links between LinID Identity Manager
 * and https://linid.org/, as well as between LINAGORA and LINAGORA.com, and (iii) refrain from infringing LINAGORA
 * intellectual property rights over its trademarks and commercial brands. Other Additional Terms apply, see
 * <http://www.linagora.com/licenses/> for more details.
 *
 * This program is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; without even the implied
 * warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the GNU Affero General Public License for more
 * details.
 *
 * You should have received a copy of the GNU Affero General Public License and its applicable Additional Terms for
 * LinID Identity Manager along with this program. If not, see <http://www.gnu.org/licenses/> for the GNU Affero
 * General Public License version 3 and <http://www.linagora.com/licenses/> for the Additional Terms applicable to the
 * LinID Identity Manager software.
 */

package io.github.linagora.linid.im.sync.config;

import java.util.Map;
import org.springframework.boot.context.properties.ConfigurationProperties;
import org.springframework.boot.context.properties.bind.DefaultValue;

/**
 * Configuration of the {@code sync-data.job} section: the sources read to build the account payloads, the template
 * of the payloads, and the templates of the claims of the OpenID Connect scopes.
 *
 * @param sources settings of each source by name, the name of a table or a view of the linid-api database, empty when
 *     no source is configured
 * @param mapping JSON template of the payload, whose values are Jinjava expressions inserted with the {@code tojson}
 *     filter, and whose variables are the sources, holding the columns of the row of the account
 * @param scopes  JSON object template of the claims of each standard OpenID Connect scope, by scope name, rendered
 *     like the claims template of the applications, with the variables {@code payload}, {@code allow} and
 *     {@code roles}. application.yaml gives a default for the five standard scopes; the external configuration can
 *     override any of them, its entries being merged with the defaults
 */
@ConfigurationProperties(prefix = "sync-data.job")
public record SyncDataProperties(@DefaultValue Map<String, SourceProperties> sources, String mapping,
                                 @DefaultValue Map<String, String> scopes) {
}
